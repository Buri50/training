import UIKit
import WebKit

/// Zeigt die Oberfläche der App und verbindet sie mit den Funktionen des iPhones.
final class AppAnsicht: UIViewController, WKNavigationDelegate, WKUIDelegate {
    static let start = URL(string: "trainingsbuch://app/index.html")!

    private var web: WKWebView!
    private var bruecke: Bruecke!
    private var farbe: NSKeyValueObservation?
    private var dunkel = true

    override var preferredStatusBarStyle: UIStatusBarStyle { dunkel ? .lightContent : .darkContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "Hintergrund")

        let konfiguration = WKWebViewConfiguration()
        konfiguration.setURLSchemeHandler(Dateien(), forURLScheme: "trainingsbuch")
        konfiguration.allowsInlineMediaPlayback = true
        bruecke = Bruecke(ansicht: self)
        konfiguration.userContentController.addScriptMessageHandler(bruecke, contentWorld: .page, name: "iphone")
        konfiguration.userContentController.addUserScript(WKUserScript(source: Bruecke.skript, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        web = WKWebView(frame: view.bounds, configuration: konfiguration)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.navigationDelegate = self
        web.uiDelegate = self
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsLinkPreview = false
        #if DEBUG
        web.isInspectable = true
        #endif
        view.addSubview(web)

        farbe = web.observe(\.themeColor, options: [.new]) { [weak self] web, _ in
            var weiss: CGFloat = 0
            guard let self, let neu = web.themeColor, neu.getWhite(&weiss, alpha: nil) else { return }
            self.dunkel = weiss < 0.6
            self.view.backgroundColor = neu
            self.setNeedsStatusBarAppearanceUpdate()
        }
        web.load(URLRequest(url: Self.start))
    }

    func appAktiv() {
        web?.evaluateJavaScript("window.dispatchEvent(new Event('appaktiv'))", completionHandler: nil)
    }

    // Links nach außen, zum Beispiel YouTube, gehen in der passenden App auf.
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let ziel = navigationAction.request.url else { return .cancel }
        if ziel.scheme == "trainingsbuch" || ziel.scheme == "about" || ziel.scheme == "blob" { return .allow }
        if ziel.scheme == "https" { await UIApplication.shared.open(ziel) }
        return .cancel
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let ziel = navigationAction.request.url, ziel.scheme == "https" { UIApplication.shared.open(ziel) }
        return nil
    }

    // Nur die eigene Oberfläche darf die Kamera nutzen, und nur ohne Mikrofon. Nach der Erlaubnis fragt iOS beim ersten Mal selbst.
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(origin.protocol == "trainingsbuch" && frame.isMainFrame && type == .camera ? .grant : .deny)
    }

    // Räumt iOS die Oberfläche im Hintergrund weg, wird sie neu geladen. Die Daten liegen sicher im Speicher.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.load(URLRequest(url: Self.start))
    }
}

/// Liefert die mitgelieferten Dateien an die Oberfläche. Ins Internet geht dabei nichts.
final class Dateien: NSObject, WKURLSchemeHandler {
    private let ordner = Bundle.main.resourceURL!.standardizedFileURL
    private static let arten = ["html": "text/html; charset=utf-8", "webp": "image/webp", "png": "image/png", "js": "text/javascript; charset=utf-8", "wasm": "application/wasm", "dat": "application/octet-stream"]

    func webView(_ webView: WKWebView, start aufgabe: WKURLSchemeTask) {
        guard let ziel = aufgabe.request.url else { return }
        let pfad = ziel.path == "/" ? "/index.html" : ziel.path
        let unter = pfad == "/index.html" ? "Web" + pfad : String(pfad.dropFirst())
        let datei = ordner.appendingPathComponent(unter).standardizedFileURL
        guard datei.path.hasPrefix(ordner.path + "/"), let art = Self.arten[datei.pathExtension.lowercased()],
              let inhalt = try? Data(contentsOf: datei),
              let antwort = HTTPURLResponse(url: ziel, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": art, "Content-Length": String(inhalt.count)]) else {
            aufgabe.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        aufgabe.didReceive(antwort)
        aufgabe.didReceive(inhalt)
        aufgabe.didFinish()
    }

    func webView(_ webView: WKWebView, stop aufgabe: WKURLSchemeTask) {}
}

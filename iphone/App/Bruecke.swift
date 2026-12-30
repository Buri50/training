import UIKit
import WebKit

/// Nimmt Aufträge der Oberfläche an: Ton, Mitteilung, Apple Health, Teilen und Sicherung der Einträge.
@MainActor
final class Bruecke: NSObject, WKScriptMessageHandlerWithReply {
    private weak var ansicht: UIViewController?
    private let ablage = Ablage()

    init(ansicht: UIViewController) { self.ansicht = ansicht }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) async -> (Any?, String?) {
        guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.protocol == "trainingsbuch",
              let auftrag = message.body as? [String: Any], let was = auftrag["was"] as? String else { return (nil, "unbekannt") }
        let werte = auftrag["werte"] as? [String: Any] ?? [:]
        switch was {
        case "ton":
            Pausenmelder.shared.ton(anzahl: (werte["n"] as? NSNumber)?.intValue ?? 3)
        case "mitteilungErlauben":
            return (await Pausenmelder.shared.erlauben(), nil)
        case "pause":
            Pausenmelder.shared.melden(in: (werte["s"] as? NSNumber)?.doubleValue ?? 0)
        case "pauseWeg":
            Pausenmelder.shared.abbrechen()
        case "wach":
            UIApplication.shared.isIdleTimerDisabled = werte["an"] as? Bool ?? false
        case "healthErlauben":
            do { return (try await Gesundheit.shared.erlauben(), nil) } catch { return (nil, "health:\((error as NSError).code)") }
        case "health":
            let ab = Date(timeIntervalSince1970: ((werte["ab"] as? NSNumber)?.doubleValue ?? 0) / 1000)
            do { return (try await Gesundheit.shared.lesen(ab: ab), nil) } catch { return (nil, "health") }
        case "teilen":
            guard let name = werte["name"] as? String, let text = werte["text"] as? String else { return (nil, "teilen") }
            return (await teilen(name: name, text: text), nil)
        case "stand":
            return (ablage.lesen(), nil)
        case "sichern":
            if let stand = werte["stand"] as? String { ablage.schreiben(stand) }
        case "loeschen":
            ablage.loeschen()
        default:
            return (nil, "unbekannt")
        }
        return (true, nil)
    }

    private func teilen(name: String, text: String) async -> Bool {
        guard let ansicht, ansicht.presentedViewController == nil else { return false }
        let sauber = name.replacingOccurrences(of: "/", with: "-")
        let datei = FileManager.default.temporaryDirectory.appendingPathComponent(sauber)
        guard (try? Data(text.utf8).write(to: datei, options: [.atomic, .completeFileProtection])) != nil else { return false }
        defer { try? FileManager.default.removeItem(at: datei) }
        return await withCheckedContinuation { weiter in
            let blatt = UIActivityViewController(activityItems: [datei], applicationActivities: nil)
            var fertig = false
            blatt.completionWithItemsHandler = { _, geklappt, _, _ in
                // Schließt sich nur ein Unterfenster, bleibt das Blatt offen und meldet sich später noch einmal.
                guard !fertig else { return }
                fertig = true
                weiter.resume(returning: geklappt)
            }
            blatt.popoverPresentationController?.sourceView = ansicht.view
            blatt.popoverPresentationController?.sourceRect = CGRect(x: ansicht.view.bounds.midX, y: ansicht.view.bounds.midY, width: 1, height: 1)
            ansicht.present(blatt, animated: true)
        }
    }

    /// Läuft vor der Oberfläche: stellt `IPHONE(...)` bereit und hält eine zweite Kopie der Einträge auf dem iPhone aktuell.
    static let skript = """
    (() => {
      const sende = (was, werte) => window.webkit.messageHandlers.iphone.postMessage({ was, werte: werte || {} });
      window.IPHONE = sende;
      // Bildschirm im Training anlassen
      const wach = { request: async () => {
        await sende('wach', { an: true });
        const w = new EventTarget(); w.released = false;
        w.release = async () => { if (w.released) return; w.released = true; await sende('wach', { an: false }); w.dispatchEvent(new Event('release')); };
        return w;
      } };
      try { Object.defineProperty(navigator, 'wakeLock', { value: wach, configurable: true }); } catch (e) {}
      // Zweite Kopie der Einträge
      const P = Storage.prototype, setzen = P.setItem, weg = P.removeItem, leeren = P.clear;
      let uhr = 0, bereit = localStorage.length > 0;
      const alles = () => { const o = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); o[k] = localStorage.getItem(k); } return JSON.stringify(o); };
      const jetzt = () => { clearTimeout(uhr); uhr = 0; if (bereit) sende('sichern', { stand: alles() }).catch(() => {}); };
      const bald = () => { if (!uhr) uhr = setTimeout(jetzt, 1500); };
      P.setItem = function (k, v) { setzen.call(this, k, v); if (this === localStorage) bald(); };
      P.removeItem = function (k) { weg.call(this, k); if (this === localStorage) bald(); };
      P.clear = function () { leeren.call(this); if (this === localStorage) { clearTimeout(uhr); uhr = 0; sende('loeschen').catch(() => {}); } };
      document.addEventListener('visibilitychange', () => { if (document.hidden && uhr) jetzt(); });
      // Ist der Speicher leer, obwohl es eine Kopie gibt, wird sie zurückgeholt
      if (!bereit) sende('stand').then(s => {
        const o = s ? JSON.parse(s) : null;
        if (o && Object.keys(o).length) { leeren.call(localStorage); for (const k in o) setzen.call(localStorage, k, o[k]); location.reload(); return; }
        bereit = true; bald();
      }).catch(() => { bereit = true; });
    })();
    """
}

/// Zweite Kopie der Einträge als Datei, falls iOS den Speicher der Oberfläche einmal leert.
struct Ablage {
    private var datei: URL {
        let ordner = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        return ordner.appendingPathComponent("stand.json")
    }

    func lesen() -> String? { try? String(contentsOf: datei, encoding: .utf8) }
    func schreiben(_ stand: String) { try? Data(stand.utf8).write(to: datei, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    func loeschen() { try? FileManager.default.removeItem(at: datei) }
}

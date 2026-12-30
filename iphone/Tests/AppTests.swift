import HealthKit
import WebKit
import XCTest
@testable import Trainingsbuch

final class AppTests: XCTestCase {
    /// Falsche Einheiten würden die App beim Lesen abstürzen lassen.
    func testEinheitenPassen() {
        for wert in Gesundheit.messwerte {
            guard let typ = HKObjectType.quantityType(forIdentifier: HKQuantityTypeIdentifier(rawValue: "HKQuantityTypeIdentifier" + wert.typ)) else {
                XCTFail("Typ unbekannt: \(wert.typ)")
                continue
            }
            XCTAssertTrue(typ.is(compatibleWith: HKUnit(from: wert.einheit)), wert.typ)
        }
    }

    func testTonIstEineWavDatei() throws {
        let daten = Pausenmelder.klang(anzahl: 3)
        XCTAssertEqual(daten.count, 44 + Int(22050 * 1.2) * 2, accuracy: 4)
        XCTAssertNoThrow(try AVAudioPlayerProbe.dauer(daten))
    }

    func testAblage() {
        let ablage = Ablage()
        let vorher = ablage.lesen()
        ablage.schreiben("{\"tb\":\"ä\"}")
        XCTAssertEqual(ablage.lesen(), "{\"tb\":\"ä\"}")
        ablage.loeschen()
        XCTAssertNil(ablage.lesen())
        if let vorher { ablage.schreiben(vorher) }
    }

    func testDateienSindDabei() {
        for pfad in ["Web/index.html", "rep", "rep2", "scan/zxing.js", "scan/zxing.wasm"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: Bundle.main.resourceURL!.appendingPathComponent(pfad).path), pfad)
        }
    }

    /// Lädt den Strichcode-Leser in der echten Oberfläche und liest damit einen gezeichneten Strichcode.
    @MainActor
    func testStrichcode() async throws {
        let ansicht = AppAnsicht()
        let fenster = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first)
        ansicht.view.frame = fenster.bounds
        fenster.addSubview(ansicht.view)
        defer { ansicht.view.removeFromSuperview() }
        let web = try XCTUnwrap(ansicht.view.subviews.compactMap { $0 as? WKWebView }.first)
        var bereit = false
        for _ in 0..<90 where !bereit {
            try await Task.sleep(nanoseconds: 1_000_000_000)
            bereit = (try? await web.evaluateJavaScript("typeof ready!=='undefined'&&ready===true")) as? Bool ?? false
        }
        XCTAssertTrue(bereit, "Oberfläche nicht bereit")
        let kamera = try await web.evaluateJavaScript("!!(window.isSecureContext&&navigator.mediaDevices&&navigator.mediaDevices.getUserMedia)") as? Bool
        XCTAssertEqual(kamera, true, "Kamera steht der Oberfläche nicht offen")
        let nummer = try await web.callAsyncJavaScript(Self.strichcode, arguments: ["code": "4008400402222"], contentWorld: .page) as? String
        XCTAssertEqual(nummer, "4008400402222")
        let anzahl = try await web.evaluateJavaScript("Object.values(INFO).filter(x=>/^Kettlebell/.test(x.e||'')).length") as? Int ?? 0
        XCTAssertGreaterThan(anzahl, 80)
    }

    private static let strichcode = """
    const L=['0001101','0011001','0010011','0111101','0100011','0110001','0101111','0111011','0110111','0001011'],
      P=['LLLLLL','LLGLGG','LLGGLG','LLGGGL','LGLLGG','LGGLLG','LGGGLL','LGLGLG','LGLGGL','LGGLGL'][+code[0]],
      um=s=>[...s].map(x=>x==='1'?'0':'1').join(''),R=z=>um(L[z]),G=z=>[...R(z)].reverse().join('');
    let b='101';for(let i=1;i<7;i++)b+=P[i-1]==='L'?L[+code[i]]:G(+code[i]);b+='01010';for(let i=7;i<13;i++)b+=R(+code[i]);b+='101';
    const c=document.createElement('canvas');c.width=600;c.height=300;const x=c.getContext('2d');x.fillStyle='#fff';x.fillRect(0,0,600,300);x.fillStyle='#000';
    [...b].forEach((z,i)=>{if(z==='1')x.fillRect(60+i*5,40,5,220)});
    return await scanLesen(await scanLaden(),x.getImageData(0,0,600,300));
    """
}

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
        for pfad in ["Web/index.html", "rep", "rep2", "scan/zxing.js", "scan/zxing.wasm", "scan/lese.js", "scan/kern.js", "scan/kern.wasm", "scan/deu.dat"] {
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
        let werte = try await web.callAsyncJavaScript(Self.tabelle, arguments: [:], contentWorld: .page) as? String
        XCTAssertEqual(werte, "[244,23,[9.4,1.3,14,3.5,5.5,1]]", "Nährwerttabelle nicht richtig gelesen")
    }

    /// Zeichnet eine Nährwerttabelle und lässt sie von der Texterkennung lesen.
    private static let tabelle = """
    const c=document.createElement('canvas');c.width=900;c.height=700;const x=c.getContext('2d');x.fillStyle='#fff';x.fillRect(0,0,900,700);x.fillStyle='#111';x.font='36px Helvetica,Arial,sans-serif';
    [['Nährwerte','je 100 g'],['Brennwert','1018 kJ / 244 kcal'],['Fett','9,4 g'],['davon gesättigte Fettsäuren','1,3 g'],['Kohlenhydrate','14 g'],['davon Zucker','3,5 g'],['Ballaststoffe','5,5 g'],['Eiweiß','23 g'],['Salz','1,0 g']].forEach(([a,b],i)=>{x.textAlign='left';x.fillText(a,40,70+i*70);x.textAlign='right';x.fillText(b,860,70+i*70)});
    const f=await new Promise(o=>c.toBlob(o,'image/png'));
    try{const v=await tabLesen(f,()=>{});return JSON.stringify([v.k,v.p,v.w])}catch(e){return 'Fehler: '+(e&&e.message||e)}
    """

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

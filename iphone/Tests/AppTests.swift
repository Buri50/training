import HealthKit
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
        for pfad in ["Web/index.html", "rep", "rep2"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: Bundle.main.resourceURL!.appendingPathComponent(pfad).path), pfad)
        }
    }
}

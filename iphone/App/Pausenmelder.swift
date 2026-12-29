import AVFoundation
import UIKit
import UserNotifications

/// Sagt Bescheid, wenn die Pause vorbei ist: offen mit einem Ton, gesperrt mit einer Mitteilung. Musik läuft weiter.
@MainActor
final class Pausenmelder: NSObject, UNUserNotificationCenterDelegate, AVAudioPlayerDelegate {
    static let shared = Pausenmelder()
    private let kennung = "pause"
    private var spieler: AVAudioPlayer?
    private var zentrale: UNUserNotificationCenter { .current() }

    func vorbereiten() { zentrale.delegate = self }

    func erlauben() async -> Bool {
        (try? await zentrale.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func melden(in sekunden: Double) {
        abbrechen()
        guard sekunden >= 1, sekunden <= 3600 else { return }
        let inhalt = UNMutableNotificationContent()
        inhalt.title = "Pause vorbei"
        inhalt.body = "Weiter geht es mit dem nächsten Satz."
        inhalt.sound = .default
        let ausloeser = UNTimeIntervalNotificationTrigger(timeInterval: sekunden, repeats: false)
        zentrale.add(UNNotificationRequest(identifier: kennung, content: inhalt, trigger: ausloeser))
    }

    func abbrechen() {
        zentrale.removePendingNotificationRequests(withIdentifiers: [kennung])
        zentrale.removeDeliveredNotifications(withIdentifiers: [kennung])
    }

    // Ist die App offen, reicht der Ton in der App.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [] }

    func ton(anzahl: Int) {
        guard UIApplication.shared.applicationState == .active else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let sitzung = AVAudioSession.sharedInstance()
        // Musik anderer Apps wird nur kurz leiser und nicht angehalten.
        try? sitzung.setCategory(.playback, mode: .default, options: [.mixWithOthers, .duckOthers])
        try? sitzung.setActive(true)
        spieler = try? AVAudioPlayer(data: Self.klang(anzahl: max(1, min(anzahl, 5))))
        spieler?.delegate = self
        spieler?.play()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Kurze Töne als WAV-Daten, 0,25 Sekunden lang im Abstand von 0,4 Sekunden.
    nonisolated static func klang(anzahl: Int) -> Data {
        let rate = 22050
        let laenge = Int(Double(rate) * (0.4 * Double(anzahl)))
        var werte = [Int16](repeating: 0, count: laenge)
        let dauer = Int(Double(rate) * 0.25)
        for nummer in 0..<anzahl {
            let anfang = Int(Double(rate) * 0.4 * Double(nummer))
            for i in 0..<dauer where anfang + i < laenge {
                let blende = min(1, Double(i) / 200, Double(dauer - i) / 600)
                werte[anfang + i] = Int16(sin(Double(i) / Double(rate) * 2 * Double.pi * 880) * 20000 * blende)
            }
        }
        var daten = Data()
        func text(_ s: String) { daten.append(contentsOf: Array(s.utf8)) }
        func zahl32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { daten.append(contentsOf: $0) } }
        func zahl16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { daten.append(contentsOf: $0) } }
        text("RIFF"); zahl32(36 + laenge * 2); text("WAVEfmt "); zahl32(16); zahl16(1); zahl16(1)
        zahl32(rate); zahl32(rate * 2); zahl16(2); zahl16(16); text("data"); zahl32(laenge * 2)
        for wert in werte { withUnsafeBytes(of: wert.littleEndian) { daten.append(contentsOf: $0) } }
        return daten
    }
}

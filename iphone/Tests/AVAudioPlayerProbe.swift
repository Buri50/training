import AVFoundation

enum AVAudioPlayerProbe {
    static func dauer(_ daten: Data) throws -> TimeInterval { try AVAudioPlayer(data: daten).duration }
}

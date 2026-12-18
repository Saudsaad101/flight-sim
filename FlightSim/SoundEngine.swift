import Foundation
import AVFoundation
import UIKit

/// أصوات مولدة برمجياً: ضجيج محرك متصاعد مع الخانق، ونغمات تحذير،
/// ونداءات بصوت مولد إنجليزي مع ترجمة عربية اختيارية.
final class SoundEngine {
    static let shared = SoundEngine()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let synth = AVSpeechSynthesizer()
    private var started = false
    var enabled = true

    private init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: nil)
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func startEngineSound() {
        guard enabled, !started else { return }
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let frames = AVAudioFrameCount(44100)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        let data = buffer.floatChannelData![0]
        var last: Float = 0
        for i in 0..<Int(frames) {
            // ضجيج مرشح منخفضاً يشبه هدير محرك نفاث
            let white = Float.random(in: -1...1)
            last = last * 0.92 + white * 0.08
            let hum = sin(Float(i) * 2 * .pi * 90 / 44100) * 0.05
            data[i] = last * 1.6 + hum
        }
        if !engine.isRunning { try? engine.start() }
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.volume = 0.05
        player.play()
        started = true
    }

    func setThrottle(_ percent: Double) {
        guard started else { return }
        player.volume = Float(0.04 + percent / 100 * 0.5)
        player.rate = Float(0.8 + percent / 100 * 0.7)
    }

    func stopEngineSound() {
        player.stop()
        started = false
    }

    func beep(frequency: Double = 880, duration: Double = 0.25) {
        guard enabled else { return }
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let frames = AVAudioFrameCount(44100 * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        let data = buffer.floatChannelData![0]
        for i in 0..<Int(frames) {
            let fade = 1 - Float(i) / Float(frames)
            data[i] = sin(Float(i) * 2 * .pi * Float(frequency) / 44100) * 0.3 * fade
        }
        if !engine.isRunning { try? engine.start() }
        let p = AVAudioPlayerNode()
        engine.attach(p)
        engine.connect(p, to: engine.mainMixerNode, format: format)
        p.scheduleBuffer(buffer) { [weak self] in
            DispatchQueue.main.async { self?.engine.detach(p) }
        }
        p.play()
    }

    /// نداء إنجليزي واقعي، تليه ترجمة عربية إذا فُعّلت.
    func callout(_ english: String, arabic: String? = nil, translate: Bool) {
        guard enabled else { return }
        let u = AVSpeechUtterance(string: english)
        u.voice = AVSpeechSynthesisVoice(language: "en-US")
        u.rate = 0.52
        synth.speak(u)
        if translate, let arabic {
            let a = AVSpeechUtterance(string: arabic)
            a.voice = AVSpeechSynthesisVoice(language: "ar-SA")
            a.rate = 0.55
            synth.speak(a)
        }
    }

    func speakArabic(_ text: String) {
        guard enabled else { return }
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "ar-SA")
        u.rate = 0.55
        synth.speak(u)
    }

    func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

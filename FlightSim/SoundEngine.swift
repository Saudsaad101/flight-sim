import Foundation
import AVFoundation
import UIKit

/// الصوت الرئيس تسجيل A320 حقيقي مرخص. لا طبقات ضجيج مولدة مستمرة:
/// كانت تعطي إحساس مذياع بلا إشارة. المولد مقتصر على أصوات قصيرة
/// خفيفة (عجلات/قلابات/لمس/تحذير) ونداءات إنجليزية مع ترجمة اختيارية.
final class SoundEngine {
    static let shared = SoundEngine()
    private let engine = AVAudioEngine()
    private let synth = AVSpeechSynthesizer()
    /// طبقة صوت حقيقية قابلة للاستبدال: ملف واحد يبدل دون تغيير منطق المحاكي.
    /// التسجيل: George Papargyris، CC BY 4.0، مقطع نظيف بلا إعلانات، معالج لمنظور القمرة.
    private var realEngine: AVAudioPlayer?
    private var started = false
    var enabled = true
    /// سرعة النطق: مضاعف يحفظه المستخدم، الافتراضي أسرع من السابق بوضوح.
    var speechRateFactor: Double {
        get {
            let v = UserDefaults.standard.double(forKey: "speechRateFactor")
            return v == 0 ? 1.3 : min(2.0, max(0.8, v))
        }
        set { UserDefaults.standard.set(min(2.0, max(0.8, newValue)), forKey: "speechRateFactor") }
    }
    /// صيغة واحدة صريحة لكل الوصلات وكل الـbuffers.
    /// الوصل بـ format: nil ثم جدولة buffers أحادية 44100Hz كان يسبب
    /// تعارض صيغة ينهار به AVAudioEngine عند تشغيل المحركات.
    private let audioFormat: AVAudioFormat
    /// عقد جاهزة للأصوات القصيرة، موصولة منذ البداية، حتى لا نضيف
    /// أو نفصل عقداً أثناء تشغيل المحرك.
    private let oneShotPlayers: [AVAudioPlayerNode]
    private var nextOneShot = 0

    private init() {
        // جلسة الصوت أولاً حتى تستقر صيغة العتاد قبل أي وصل.
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        audioFormat = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)
            ?? engine.mainMixerNode.outputFormat(forBus: 0)
        oneShotPlayers = (0..<8).map { _ in AVAudioPlayerNode() }
        for p in oneShotPlayers {
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: audioFormat)
        }
    }

    /// لا نشغّل أي عقدة إلا والمحرك يعمل فعلاً؛ play() على محرك
    /// متوقف يرمي استثناءً ينهار به التطبيق.
    private func ensureEngineRunning() -> Bool {
        if engine.isRunning { return true }
        do {
            try engine.start()
            return engine.isRunning
        } catch {
            return false
        }
    }

    /// Buffer بصيغة audioFormat نفسها، يملأ كل قنواته بقيمة العينة.
    private func makeBuffer(seconds: Double, sample: (Int) -> Float) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(audioFormat.sampleRate * seconds)
        guard frames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: frames),
              let channels = buffer.floatChannelData else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) {
            let value = sample(i)
            for ch in 0..<Int(audioFormat.channelCount) {
                channels[ch][i] = value
            }
        }
        return buffer
    }

    func startEngineSound() {
        guard enabled, !started else { return }
        // إن فشل بدء المحرك نتجاوز الطبقات المولدة ونبقي التسجيل
        // الحقيقي والنداءات، بدل الانهيار.
        // لا طبقات ضجيج مولدة مستمرة إطلاقاً؛ التسجيل الحقيقي وحده.
        if let url = Bundle.main.url(forResource: "engine-loop", withExtension: "mp3"),
           let player = try? AVAudioPlayer(contentsOf: url) {
            player.numberOfLoops = -1
            player.enableRate = true
            player.volume = 0.35
            player.prepareToPlay()
            player.play()
            realEngine = player
        }
        started = true
    }

    /// مستويات الصوت تتبع الخانق وسرعة الهواء كما في الطائرة الحقيقية.
    func setFlight(throttle: Double, speed: Double) {
        guard started else { return }
        // التسجيل الحقيقي هو الصوت الوحيد المستمر، بحجم واضح.
        // مدى معدل ضيق حتى لا يتشوه الصوت كالمذياع.
        let t = min(100, max(0, throttle)) / 100
        realEngine?.volume = Float(min(1.0, 0.30 + t * 0.62 + speed / 450 * 0.08))
        realEngine?.rate = Float(0.88 + t * 0.24)
    }

    func setThrottle(_ percent: Double) { setFlight(throttle: percent, speed: 0) }

    func stopEngineSound() {
        realEngine?.stop(); realEngine = nil
        started = false
    }

    // MARK: - أصوات ميكانيكية

    /// تشغيل صوت قصير على عقدة جاهزة من المجموعة، بلا إضافة أو فصل
    /// عقد أثناء عمل المحرك.
    private func playOneShot(_ buffer: AVAudioPCMBuffer) {
        guard ensureEngineRunning() else { return }
        let p = oneShotPlayers[nextOneShot % oneShotPlayers.count]
        nextOneShot += 1
        p.stop()
        p.scheduleBuffer(buffer, at: nil, options: [])
        p.play()
    }

    private func burst(duration: Double, filter: Float, level: Float, thump: Float = 0) {
        guard enabled else { return }
        let rate = Float(audioFormat.sampleRate)
        var last: Float = 0
        guard let buffer = makeBuffer(seconds: duration, sample: { i in
            let white = Float.random(in: -1...1)
            last = last * filter + white * (1 - filter)
            let decay = exp(-Float(i) / (rate * Float(duration) * 0.35))
            let low = sin(Float(i) * 2 * .pi * 55 / rate) * thump * decay
            return last * level * decay + low
        }) else { return }
        playOneShot(buffer)
    }

    /// صوت نزول العجلات: هدير هواء وطقطقة قفل.
    func gearSound() {
        burst(duration: 1.2, filter: 0.92, level: 0.18)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.burst(duration: 0.25, filter: 0.85, level: 0.25, thump: 0.3)
            self?.haptic(.rigid)
        }
    }

    /// صوت تحرك القلابات: أزيز محرك كهربائي قصير.
    func flapsSound() {
        beep(frequency: 220, duration: 0.7, level: 0.05)
        burst(duration: 0.7, filter: 0.96, level: 0.08)
    }

    /// صدمة اللمس: ضربة منخفضة واهتزاز.
    func touchdownSound() {
        burst(duration: 0.6, filter: 0.94, level: 0.3, thump: 0.7)
        haptic(.heavy)
    }

    func beep(frequency: Double = 880, duration: Double = 0.25, level: Float = 0.3) {
        guard enabled else { return }
        let rate = Float(audioFormat.sampleRate)
        let frames = rate * Float(duration)
        guard let buffer = makeBuffer(seconds: duration, sample: { i in
            let fade = 1 - Float(i) / frames
            return sin(Float(i) * 2 * .pi * Float(frequency) / rate) * level * fade
        }) else { return }
        playOneShot(buffer)
    }

    /// تحذيرات مميزة: الانهيار نغمة متقطعة حادة، والأرض نغمة منخفضة مزدوجة.
    func warning(stall: Bool) {
        if stall {
            beep(frequency: 980, duration: 0.18, level: 0.35)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
                self?.beep(frequency: 980, duration: 0.18, level: 0.35)
            }
        } else {
            beep(frequency: 440, duration: 0.3, level: 0.35)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.beep(frequency: 440, duration: 0.3, level: 0.35)
            }
        }
    }

    /// نداء إنجليزي واقعي، تليه ترجمة عربية إذا فُعّلت.
    func callout(_ english: String, arabic: String? = nil, translate: Bool) {
        guard enabled else { return }
        // النداء الجديد يلغي القديم حتى لا تتراكم النداءات عند التسريع.
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: english)
        u.voice = AVSpeechSynthesisVoice(language: "en-US")
        u.rate = Float(min(0.78, 0.52 * speechRateFactor))
        u.pitchMultiplier = 0.92
        synth.speak(u)
        if translate, let arabic {
            let a = AVSpeechUtterance(string: arabic)
            a.voice = AVSpeechSynthesisVoice(language: "ar-SA")
            a.rate = Float(min(0.78, 0.55 * speechRateFactor))
            synth.speak(a)
        }
    }

    func speakArabic(_ text: String) {
        guard enabled else { return }
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "ar-SA")
        u.rate = Float(min(0.78, 0.55 * speechRateFactor))
        synth.speak(u)
    }

    func previewSpeechRate() {
        callout("V1, rotate, positive rate, gear up.", arabic: "هذه سرعة النطق الحالية", translate: true)
    }

    func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

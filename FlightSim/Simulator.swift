import Foundation
import SwiftUI

enum Mode: String, CaseIterable, Identifiable {
    case simplified = "المبسط"
    case professional = "الاحترافي"
    var id: String { rawValue }
}

enum Phase: String {
    case setup = "الإعداد"
    case checklist = "قائمة الفحص"
    case engines = "تشغيل المحركات"
    case takeoff = "الإقلاع"
    case airborne = "الطيران"
    case approach = "الاقتراب"
    case rollout = "التدحرج بعد الهبوط"
    case finished = "انتهت الرحلة"
    case failed = "انتهت الرحلة بحادث"
}

/// محرك طيران مبسط واقعي الإحساس، رحلة الرياض إلى جدة بأسلوب A320.
final class Simulator: ObservableObject {
    // الثوابت الجغرافية
    let originLat = 24.9576, originLon = 46.6988   // مطار الملك خالد
    let destLat = 21.6796, destLon = 39.1565       // مطار الملك عبدالعزيز
    let originElev = 2049.0, destElev = 48.0       // قدم
    let runwayHeading = 340.0                        // مدرج 34 جدة

    @Published var mode: Mode = .simplified
    @Published var phase: Phase = .setup
    @Published var checklist: [String] = []
    @Published var checklistDone: [Bool] = []
    @Published var enginesOn = false
    @Published var throttle = 0.0          // بالمئة
    @Published var speed = 0.0             // عقدة
    @Published var altitude = 2049.0       // قدم فوق سطح البحر
    @Published var heading = 330.0         // درجة
    @Published var pitch = 0.0             // درجة
    @Published var verticalSpeed = 0.0     // قدم/دقيقة
    @Published var targetHeading = 242.0
    @Published var targetAltitude = 35000.0
    @Published var targetSpeed = 450.0
    @Published var autopilot = false
    @Published var gearDown = true
    @Published var flaps = 0               // 0...3
    @Published var distanceRemaining = 850.0  // كم
    private var posEast = 0.0   // كم شرق جدة
    private var posNorth = 0.0  // كم شمال جدة
    private var minDistanceInApproach = Double.greatestFiniteMagnitude
    private var finalApproach = false
    @Published var runwayRemaining = 4200.0   // متر
    @Published var windDirection = 300.0
    @Published var windSpeed = 12.0        // عقدة
    @Published var timeScale = 10.0
    @Published var translateCallouts = true
    @Published var soundOn = true
    @Published var atcMessage = "أهلاً بك في قمرة القيادة. اختر النمط وابدأ الرحلة من الرياض إلى جدة."
    @Published var scoreText = ""
    @Published var turbulence = false

    private var timer: Timer?
    private var calledV1 = false, calledRotate = false, calledPositive = false
    private var lastCalloutAltitude = Int.max
    private var approachAnnounced = false
    private var cruiseAnnounced = false
    private var stallWarnedAt = Date.distantPast
    private var turbulenceUntil = Date.distantPast
    private var nextTurbulence = Date().addingTimeInterval(90)
    private var touchdownVS = 0.0, touchdownSpeed = 0.0

    var totalDistance: Double {
        haversine(lat1: originLat, lon1: originLon, lat2: destLat, lon2: destLon)
    }
    var routeBearing: Double {
        bearing(lat1: originLat, lon1: originLon, lat2: destLat, lon2: destLon)
    }
    var latitude: Double { destLat + posNorth / 111.0 }
    var longitude: Double { destLon + posEast / (111.0 * cos(destLat * .pi / 180)) }
    /// الاتجاه من الطائرة إلى مطار جدة
    var bearingToDest: Double { norm(atan2(-posEast, -posNorth) * 180 / .pi) }
    private var progress: Double {
        min(1, max(0, 1 - distanceRemaining / totalDistance))
    }
    var altitudeAboveGround: Double {
        let ground = originElev + (destElev - originElev) * progress
        return max(0, altitude - ground)
    }
    var checklistComplete: Bool { !checklistDone.isEmpty && checklistDone.allSatisfy { $0 } }

    // MARK: - بدء وإعادة

    func startFlight() {
        stopTimer()
        phase = .checklist
        enginesOn = false
        throttle = 0; speed = 0; altitude = originElev
        heading = 330; pitch = 0; verticalSpeed = 0
        targetHeading = routeBearing.rounded()
        targetAltitude = 35000; targetSpeed = 450
        autopilot = false; gearDown = true; flaps = 1
        distanceRemaining = totalDistance
        let back = (routeBearing + 180) * .pi / 180
        posEast = totalDistance * sin(back) * -1
        posNorth = totalDistance * cos(back) * -1
        // الرياض شمال شرق جدة: إزاحة موجبة شرقاً وشمالاً
        posEast = abs(posEast); posNorth = abs(posNorth)
        minDistanceInApproach = .greatestFiniteMagnitude
        finalApproach = false
        runwayRemaining = 4200
        windDirection = Double(Int.random(in: 260...340))
        windSpeed = mode == .professional ? Double(Int.random(in: 15...28)) : Double(Int.random(in: 6...16))
        calledV1 = false; calledRotate = false; calledPositive = false
        lastCalloutAltitude = Int.max
        approachAnnounced = false; cruiseAnnounced = false
        scoreText = ""
        checklist = mode == .simplified
            ? ["Parking Brake: ON", "Fuel: CHECKED", "Flaps: SET 1", "Seat Belts: ON", "Takeoff Briefing: COMPLETE"]
            : ["Battery: ON", "APU: START", "Fuel Pumps: ON", "Hydraulics: CHECKED", "Flight Plan: ENTERED",
               "V1 Vr V2: SET", "Parking Brake: ON", "Fuel Quantity: CHECKED", "Flaps: SET 1",
               "Transponder: AUTO", "Seat Belts: ON", "Takeoff Briefing: COMPLETE"]
        checklistDone = Array(repeating: false, count: checklist.count)
        atc("Riyadh Ground, Saudi 320, request startup and pushback. Wind \(Int(windDirection)) at \(Int(windSpeed)).",
            "برج الرياض الأرضي: اطلب تشغيل المحركات. الرياح \(Int(windDirection)) درجة بسرعة \(Int(windSpeed)) عقدة. أكمل قائمة الفحص أولاً.")
        startTimer()
    }

    func toggleChecklist(_ i: Int) {
        checklistDone[i].toggle()
        SoundEngine.shared.haptic(.light)
        if checklistComplete {
            phase = .engines
            announce("Checklist complete. Start engines.", "اكتملت قائمة الفحص. شغّل المحركات.")
        }
    }

    func startEngines() {
        guard checklistComplete else { return }
        enginesOn = true
        SoundEngine.shared.enabled = soundOn
        SoundEngine.shared.startEngineSound()
        SoundEngine.shared.setThrottle(12)
        phase = .takeoff
        atc("Saudi 320, cleared for takeoff runway 33 Right. Wind \(Int(windDirection)) at \(Int(windSpeed)).",
            "مصرح بالإقلاع من المدرج 33 الأيمن. ادفع الخانق تدريجياً حتى 90 بالمئة.")
    }

    // MARK: - تحكم

    func setThrottle(_ v: Double) {
        throttle = min(100, max(0, v))
        SoundEngine.shared.setFlight(throttle: enginesOn ? max(12, throttle) : 0, speed: speed)
    }
    func rotate() {
        guard phase == .takeoff else { return }
        if speed < 135 {
            announce("Too early. Wait for rotate speed.", "مبكر. انتظر سرعة الرفع 150 عقدة.")
            return
        }
        pitch = 12
    }
    func adjustPitch(_ d: Double) { pitch = min(18, max(-8, pitch + d)) }
    func turn(_ d: Double) {
        heading = norm(heading + d)
        targetHeading = heading
    }
    func setTargetHeading(_ v: Double) { targetHeading = norm(v) }
    func setTargetAltitude(_ v: Double) { targetAltitude = min(41000, max(1000, v)) }
    func toggleGear() {
        gearDown.toggle()
        announce(gearDown ? "Gear down." : "Gear up.", gearDown ? "العجلات نازلة." : "العجلات مرفوعة.")
        SoundEngine.shared.gearSound()
    }
    func cycleFlaps() {
        flaps = (flaps + 1) % 4
        announce("Flaps \(flaps).", "القلابات على \(flaps).")
        SoundEngine.shared.flapsSound()
    }
    func toggleAutopilot() {
        if mode == .professional && altitudeAboveGround < 1000 && phase != .setup {
            announce("Autopilot not available below one thousand feet.",
                     "الطيار الآلي غير متاح تحت ألف قدم في النمط الاحترافي.")
            return
        }
        autopilot.toggle()
        announce(autopilot ? "Autopilot on." : "Autopilot off.",
                 autopilot ? "الطيار الآلي يعمل." : "الطيار الآلي متوقف.")
    }

    func announceInstruments() {
        let text = "الارتفاع \(Int(altitude)) قدم، السرعة \(Int(speed)) عقدة، الاتجاه \(Int(heading)) درجة، "
            + "معدل \(verticalSpeed >= 0 ? "الصعود" : "النزول") \(abs(Int(verticalSpeed))) قدم بالدقيقة، "
            + "المسافة المتبقية إلى جدة \(Int(distanceRemaining)) كيلومتر، "
            + "الإحداثيات خط عرض \(String(format: "%.3f", latitude)) وخط طول \(String(format: "%.3f", longitude))."
        atcMessage = text
        SoundEngine.shared.speakArabic(text)
    }

    // MARK: - محاكاة

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }
    private func stopTimer() { timer?.invalidate(); timer = nil }

    private func tick() {
        let dt = 0.5 * timeScale   // ثواني محاكاة
        if enginesOn {
            SoundEngine.shared.setFlight(throttle: max(12, throttle), speed: speed)
        }
        switch phase {
        case .takeoff: tickTakeoff(dt)
        case .airborne, .approach: tickAirborne(dt)
        case .rollout: tickRollout(dt)
        default: break
        }
    }

    private func tickTakeoff(_ dt: Double) {
        guard enginesOn else { return }
        let target = throttle * 2.4
        speed += (target - speed) * min(1, dt * 0.06)
        runwayRemaining -= speed * 0.514 * dt   // عقدة إلى م/ث
        if speed >= 140 && !calledV1 {
            calledV1 = true
            announce("V1.", "سرعة القرار، لا إلغاء بعد الآن.")
        }
        if speed >= 150 && !calledRotate {
            calledRotate = true
            announce("Rotate.", "ارفع المقدمة الآن بزر Rotate.")
        }
        if pitch >= 8 && speed >= 145 {
            phase = .airborne
            verticalSpeed = 1800
            SoundEngine.shared.haptic(.heavy)
            announce("Positive climb.", "صعود إيجابي. ارفع العجلات.")
            calledPositive = true
        } else if runwayRemaining <= 0 {
            fail("تجاوزت نهاية المدرج دون إقلاع. ادفع الخانق أكثر وارفع المقدمة عند 150 عقدة.")
        }
    }

    private func tickAirborne(_ dt: Double) {
        // الطيار الآلي
        if autopilot {
            var effectiveTarget = targetAltitude
            if phase == .approach {
                // مسار نزول تدريجي نحو المدرج، تحقق منه بمحاكاة رقمية كاملة
                effectiveTarget = destElev + distanceRemaining * 150
                // توجيه لنقطة اقتراب جنوب شرق المطار ثم اتجاه مباشر له
                let fafDistance = hypot(posEast - 15, posNorth + 26)
                if fafDistance < 12 { finalApproach = true }
                targetHeading = finalApproach ? bearingToDest
                    : norm(atan2(15 - posEast, -26 - posNorth) * 180 / .pi)
                targetSpeed = distanceRemaining > 100 ? 250 : distanceRemaining > 40 ? 180 : 140
            }
            let altError = effectiveTarget - altitude
            let feedforward = phase == .approach ? -5.0 : 0.0
            pitch = min(phase == .approach ? 0 : 14, max(-12, feedforward + altError / 100))
            let hDiff = angleDiff(targetHeading, heading)
            heading = norm(heading + max(-3 * dt, min(3 * dt, hDiff)))
            let drag = (gearDown ? 35.0 : 0) + Double(flaps) * 18
            let desiredThrottle = min(95, max(20, (targetSpeed + drag) / 4.8))
            setThrottle(throttle + (desiredThrottle - throttle) * min(1, dt * 0.05))
        }
        // السرعة نحو هدف الخانق مع مقاومة العجلات والقلابات
        var target = throttle * 4.8
        if gearDown { target -= 35 }
        target -= Double(flaps) * 18
        if altitude < 10000 { target = min(target, 290) }
        speed += (target - speed) * min(1, dt * 0.03)

        // الصعود والنزول
        var vsTarget = pitch * max(90, speed * 0.85)
        if phase == .approach && altitudeAboveGround < 300 { vsTarget = max(vsTarget, -300) }
        if phase == .approach && altitudeAboveGround < 100 { vsTarget = max(vsTarget, -200) }
        verticalSpeed += (vsTarget - verticalSpeed) * min(1, dt * 0.08)
        altitude += verticalSpeed * dt / 60

        // تحديث الموقع الفعلي حسب الاتجاه والسرعة
        let groundSpeedKmh = speed * 1.852
        let hRad = heading * .pi / 180
        posEast += groundSpeedKmh * sin(hRad) * dt / 3600
        posNorth += groundSpeedKmh * cos(hRad) * dt / 3600
        distanceRemaining = hypot(posEast, posNorth)
        if phase == .approach {
            minDistanceInApproach = min(minDistanceInApproach, distanceRemaining)
        }

        // رياح جانبية تدفع الاتجاه قليلاً في الاحترافي
        if mode == .professional && !autopilot {
            heading = norm(heading + sin((windDirection - heading) * .pi / 180) * dt * 0.05)
        }

        handleEvents(dt)

        // مراحل الرحلة
        if !cruiseAnnounced && altitude > 33000 {
            cruiseAnnounced = true
            atc("Saudi 320, maintain flight level 350.", "وصلت ارتفاع الطيران. استمتع بالرحلة، وسرّع الزمن إن شئت.")
        }
        if !approachAnnounced && distanceRemaining < 260 {
            approachAnnounced = true
            phase = .approach
            targetAltitude = 3000
            targetSpeed = 250
            targetHeading = bearingToDest.rounded()
            if timeScale > 10 { timeScale = 10 }
            atc("Saudi 320, descend to 3000 feet, expect ILS runway 34 Jeddah.",
                "بدأ النزول التدريجي نحو جدة. خفضنا تسريع الزمن إلى 10 أضعاف. الطيار الآلي سيتبع مسار النزول ويخفف السرعة مرحلياً، وأنزل العجلات والقلابات قبل الاقتراب النهائي.")
        }

        // نداءات الارتفاع عند الاقتراب
        if phase == .approach {
            let agl = Int(altitudeAboveGround)
            for mark in [1000, 500, 400, 300, 200, 100, 50, 40, 30, 20, 10] where agl <= mark && lastCalloutAltitude > mark {
                lastCalloutAltitude = mark
                announce("\(mark).", nil)
                if mark == 50 { announce("Retard, retard.", "خفف الخانق إلى الصفر الآن.") }
            }
        }

        // تحذيرات
        if speed < 115 && altitudeAboveGround > 200 && Date() > stallWarnedAt {
            stallWarnedAt = Date().addingTimeInterval(8)
            SoundEngine.shared.warning(stall: true)
            announce("Stall, stall.", "تحذير انهيار: زد الخانق واخفض المقدمة.")
        }
        if altitudeAboveGround < 1000 && verticalSpeed < -1800 {
            SoundEngine.shared.warning(stall: false)
            announce("Sink rate. Pull up.", "معدل نزول خطير. ارفع المقدمة.")
        }

        // اللمس أو تجاوز المطار
        if altitude <= destElev + 5 && distanceRemaining < 3 {
            touchdown()
        } else if altitude <= destElev + 5 && distanceRemaining >= 3 {
            fail("لامست الأرض قبل المطار. حافظ على الارتفاع حتى الاقتراب النهائي.")
        } else if phase == .approach && distanceRemaining > minDistanceInApproach + 12 && altitudeAboveGround > 800 {
            if mode == .simplified {
                posEast = 15; posNorth = -26
                finalApproach = false
                distanceRemaining = hypot(posEast, posNorth)
                minDistanceInApproach = .greatestFiniteMagnitude
                altitude = max(altitude, 4000)
                targetHeading = bearingToDest.rounded()
                lastCalloutAltitude = Int.max
                atc("Saudi 320, go around. Vectoring you back for another approach.",
                    "تجاوزت المطار عالياً. أعدنا توجيهك لمحاولة هبوط أخرى: انزل وخفف السرعة.")
            } else {
                fail("تجاوزت المطار دون هبوط في النمط الاحترافي. خطط للنزول مبكراً.")
            }
        }
        if altitude < originElev && phase == .airborne && distanceRemaining > totalDistance - 30 && verticalSpeed < 0 {
            // هبوط مبكر بعد الإقلاع
            if altitude <= originElev + 5 { fail("عدت إلى الأرض بعد الإقلاع. حافظ على الصعود.") }
        }
    }

    private func handleEvents(_ dt: Double) {
        let now = Date()
        if now > nextTurbulence && altitudeAboveGround > 5000 {
            turbulenceUntil = now.addingTimeInterval(6)
            nextTurbulence = now.addingTimeInterval(Double.random(in: 70...150))
            announce("Turbulence.", "مطبات هوائية. ثبّت الطائرة.")
        }
        turbulence = now < turbulenceUntil
        if turbulence {
            SoundEngine.shared.haptic(.medium)
            altitude += Double.random(in: -8...8) * dt
            heading = norm(heading + Double.random(in: -0.4...0.4) * dt)
        }
    }

    private func touchdown() {
        touchdownVS = verticalSpeed
        touchdownSpeed = speed
        phase = .rollout
        SoundEngine.shared.touchdownSound()
        if !gearDown {
            fail("هبطت دون عجلات. أنزل العجلات قبل الاقتراب النهائي.")
            return
        }
        announce("Touchdown.", "لمست المدرج. خفف الخانق إلى الصفر ودع الطائرة تتباطأ.")
    }

    private func tickRollout(_ dt: Double) {
        setThrottle(max(0, throttle - dt * 20))
        speed = max(0, speed - dt * 6)
        if speed < 5 {
            phase = .finished
            stopTimer()
            SoundEngine.shared.stopEngineSound()
            evaluate()
        }
    }

    private func evaluate() {
        let vs = abs(touchdownVS)
        let speedError = abs(touchdownSpeed - 140)
        let headingError = abs(angleDiff(runwayHeading, heading))
        var points = 100.0
        points -= max(0, vs - 150) / (mode == .professional ? 6 : 10)
        points -= speedError / (mode == .professional ? 2 : 3)
        points -= headingError * (mode == .professional ? 1.2 : 0.7)
        points = max(0, min(100, points))
        let quality = vs < 200 ? "هبوط ناعم ممتاز" : vs < 400 ? "هبوط جيد" : vs < 700 ? "هبوط قاسٍ" : "هبوط عنيف"
        scoreText = "\(quality). معدل النزول عند اللمس \(Int(vs)) قدم بالدقيقة، السرعة \(Int(touchdownSpeed)) عقدة، "
            + "انحراف الاتجاه عن المدرج \(Int(headingError)) درجة. نتيجتك \(Int(points)) من 100 في النمط \(mode.rawValue)."
        atc("Saudi 320, welcome to Jeddah. Taxi to gate.", scoreText)
    }

    private func fail(_ reason: String) {
        phase = .failed
        stopTimer()
        SoundEngine.shared.stopEngineSound()
        SoundEngine.shared.haptic(.heavy)
        scoreText = reason
        atcMessage = reason
        SoundEngine.shared.speakArabic(reason)
    }

    // MARK: - مساعدات

    private func announce(_ english: String, _ arabic: String?) {
        atcMessage = arabic ?? english
        SoundEngine.shared.enabled = soundOn
        SoundEngine.shared.callout(english, arabic: arabic, translate: translateCallouts)
    }
    private func atc(_ english: String, _ arabic: String) {
        atcMessage = arabic
        SoundEngine.shared.enabled = soundOn
        SoundEngine.shared.callout(english, arabic: arabic, translate: translateCallouts, radio: true)
    }
    private func norm(_ a: Double) -> Double {
        var x = a.truncatingRemainder(dividingBy: 360)
        if x < 0 { x += 360 }
        return x
    }
    private func angleDiff(_ a: Double, _ b: Double) -> Double {
        var d = norm(a - b)
        if d > 180 { d -= 360 }
        return d
    }
    private func haversine(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let r = 6371.0
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
        return r * 2 * atan2(sqrt(a), sqrt(1 - a))
    }
    private func bearing(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let dLon = (lon2 - lon1) * .pi / 180
        let y = sin(dLon) * cos(lat2 * .pi / 180)
        let x = cos(lat1 * .pi / 180) * sin(lat2 * .pi / 180)
            - sin(lat1 * .pi / 180) * cos(lat2 * .pi / 180) * cos(dLon)
        return norm(atan2(y, x) * 180 / .pi)
    }
}

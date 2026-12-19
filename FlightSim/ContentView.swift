import SwiftUI

struct ContentView: View {
    @StateObject private var sim = Simulator()
    @State private var speechRate = SoundEngine.shared.speechRateFactor

    var body: some View {
        TabView {
            flightTab
                .tabItem { Label("الطيران", systemImage: "airplane") }
            learnTab
                .tabItem { Label("تعلم الأجهزة", systemImage: "book") }
            settingsTab
                .tabItem { Label("الإعدادات", systemImage: "gear") }
        }
    }

    // MARK: - شاشة الطيران

    private var flightTab: some View {
        NavigationStack {
            List {
                Section("الرحلة") {
                    Text("الرياض إلى جدة، طائرة بأسلوب A320، المسافة \(Int(sim.totalDistance)) كيلومتر، الاتجاه \(Int(sim.routeBearing)) درجة")
                        .accessibilityAddTraits(.isHeader)
                    Picker("النمط", selection: $sim.mode) {
                        ForEach(Mode.allCases) { m in Text(m.rawValue).tag(m) }
                    }
                    .accessibilityHint("المبسط بإرشاد ومساعدة، والاحترافي بإجراءات أطول وتقييم أصرم")
                    Button(sim.phase == .setup ? "ابدأ الرحلة" : "رحلة جديدة") { sim.startFlight() }
                        .accessibilityHint("يبدأ من قائمة الفحص في مطار الرياض")
                    Text("المرحلة: \(sim.phase.rawValue)")
                }

                Section("برج المراقبة") {
                    Text(sim.atcMessage)
                        .accessibilityLabel("رسالة البرج: \(sim.atcMessage)")
                }

                if sim.phase == .checklist || sim.phase == .engines {
                    Section("Checklist — قائمة الفحص") {
                        ForEach(Array(sim.checklist.enumerated()), id: \.offset) { i, item in
                            Button {
                                sim.toggleChecklist(i)
                            } label: {
                                HStack {
                                    Image(systemName: sim.checklistDone[i] ? "checkmark.circle.fill" : "circle")
                                    Text(item)
                                }
                            }
                            .accessibilityLabel("\(item)، \(sim.checklistDone[i] ? "منجز" : "غير منجز")")
                            .accessibilityHint("اضغط مرتين للتبديل")
                        }
                        Button("Start Engines — شغّل المحركات") { sim.startEngines() }
                            .disabled(!sim.checklistComplete)
                            .accessibilityHint(sim.checklistComplete ? "المحركات جاهزة للتشغيل" : "أكمل قائمة الفحص أولاً")
                    }
                }

                if sim.enginesOn {
                    Section("الأجهزة") {
                        instrument("Altitude", "\(Int(sim.altitude)) قدم", "الارتفاع فوق سطح البحر")
                        instrument("Airspeed", "\(Int(sim.speed)) عقدة", "السرعة الجوية")
                        instrument("Heading", "\(Int(sim.heading)) درجة", "اتجاه مقدمة الطائرة")
                        instrument("Vertical Speed", "\(Int(sim.verticalSpeed)) قدم بالدقيقة", "معدل الصعود أو النزول")
                        instrument("Distance to Jeddah", "\(Int(sim.distanceRemaining)) كيلومتر", "المسافة المتبقية إلى جدة")
                        instrument("Coordinates",
                                   "\(String(format: "%.3f", sim.latitude))، \(String(format: "%.3f", sim.longitude))",
                                   "خط العرض وخط الطول الحاليان")
                        Button("أعلن أجهزتي") { sim.announceInstruments() }
                            .accessibilityHint("يقرأ الارتفاع والسرعة والاتجاه والمعدل والمسافة والإحداثيات")
                    }

                    Section("التحكم") {
                        throttleControl
                        HStack {
                            Button("Pitch Up — ارفع المقدمة") { sim.adjustPitch(2) }
                            Spacer()
                            Button("Pitch Down — اخفض المقدمة") { sim.adjustPitch(-2) }
                        }
                        .accessibilityHint("الميل الحالي \(Int(sim.pitch)) درجة")
                        if sim.phase == .takeoff {
                            Button("Rotate — ارفع المقدمة للإقلاع") { sim.rotate() }
                                .accessibilityHint("عند سرعة 150 عقدة بعد نداء Rotate")
                        }
                        HStack {
                            Button("Turn Left — لف يساراً") { sim.turn(-10) }
                            Spacer()
                            Button("Turn Right — لف يميناً") { sim.turn(10) }
                        }
                        Button(sim.autopilot ? "Autopilot OFF — أوقف الطيار الآلي" : "Autopilot ON — شغّل الطيار الآلي") {
                            sim.toggleAutopilot()
                        }
                        .accessibilityHint("يثبت الاتجاه والارتفاع والسرعة المستهدفة")
                        Stepper("Target Heading: \(Int(sim.targetHeading)) درجة",
                                value: Binding(get: { sim.targetHeading },
                                               set: { sim.setTargetHeading($0) }),
                                in: 0...350, step: 10)
                            .accessibilityHint("الاتجاه المستهدف للطيار الآلي")
                        Stepper("Target Altitude: \(Int(sim.targetAltitude)) قدم",
                                value: Binding(get: { sim.targetAltitude },
                                               set: { sim.setTargetAltitude($0) }),
                                in: 1000...41000, step: 1000)
                            .accessibilityHint("الارتفاع المستهدف للطيار الآلي")
                        Stepper("Target Speed: \(Int(sim.targetSpeed)) عقدة",
                                value: $sim.targetSpeed, in: 120...480, step: 10)
                            .accessibilityHint("السرعة المستهدفة للطيار الآلي")
                        Button(sim.gearDown ? "Gear Up — ارفع العجلات" : "Gear Down — أنزل العجلات") {
                            sim.toggleGear()
                        }
                        .accessibilityHint(sim.gearDown ? "العجلات نازلة الآن، ارفعها بعد الإقلاع" : "العجلات مرفوعة الآن، أنزلها قبل الهبوط")
                        Button("Flaps \(sim.flaps) — بدّل القلابات") { sim.cycleFlaps() }
                            .accessibilityHint("القلابات تزيد الرفع عند السرعات المنخفضة")
                        Button {
                            let next: Double = sim.timeScale == 1 ? 10 : (sim.timeScale == 10 ? 60 : 1)
                            setTimeScale(next)
                        } label: {
                            HStack {
                                Text("سرعة المحاكاة")
                                Spacer()
                                Text(timeScaleName).foregroundStyle(.secondary)
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityLabel("سرعة المحاكاة: \(timeScaleName)")
                        .accessibilityHint("اضغط للتبديل، أو استخدم إجراءات الروتور لاختيار سرعة محددة")
                        .accessibilityAction(named: "سرعة طبيعية") { setTimeScale(1) }
                        .accessibilityAction(named: "تسريع 10 أضعاف") { setTimeScale(10) }
                        .accessibilityAction(named: "تسريع 60 ضعفاً") { setTimeScale(60) }
                    }
                }

                if !sim.scoreText.isEmpty {
                    Section("نتيجة الرحلة") {
                        Text(sim.scoreText)
                    }
                }
            }
            .navigationTitle("محاكي الطيران")
        }
    }

    private var timeScaleName: String {
        sim.timeScale == 1 ? "طبيعية" : (sim.timeScale == 60 ? "60 ضعفاً" : "10 أضعاف")
    }

    private func setTimeScale(_ value: Double) {
        sim.timeScale = value
        let name = value == 1 ? "سرعة طبيعية" : (value == 60 ? "تسريع 60 ضعفاً" : "تسريع 10 أضعاف")
        SoundEngine.shared.speakArabic("اخترت \(name)")
    }

    private func instrument(_ name: String, _ value: String, _ hint: String) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name): \(value)")
        .accessibilityHint(hint)
    }

    private var throttleControl: some View {
        VStack(alignment: .leading) {
            Text("Throttle: \(Int(sim.throttle)) بالمئة")
            HStack {
                Button("خفف الخانق") { sim.setThrottle(sim.throttle - 10) }
                    .accessibilityHint("ينقص قوة المحركات 10 بالمئة")
                Slider(value: Binding(get: { sim.throttle },
                                      set: { sim.setThrottle($0) }), in: 0...100, step: 5)
                    .accessibilityLabel("Throttle، منزلق الخانق")
                    .accessibilityValue("\(Int(sim.throttle)) بالمئة")
                    .accessibilityHint("اسحب لأعلى أو أسفل بـ VoiceOver لتعديل قوة المحركات")
                Button("زد الخانق") { sim.setThrottle(sim.throttle + 10) }
                    .accessibilityHint("يزيد قوة المحركات 10 بالمئة")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Throttle، الخانق، \(Int(sim.throttle)) بالمئة")
        .accessibilityHint("يتحكم بقوة المحركات. استخدم أزرار زد وخفف أو المنزلق")
    }

    // MARK: - التعلم

    private var learnTab: some View {
        NavigationStack {
            List(instruments) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.english).font(.headline)
                    Text("ينطق: \(item.pronunciation) — معناه: \(item.arabic)")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text(item.function).font(.body)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(item.english)، ينطق \(item.pronunciation)، معناه \(item.arabic). \(item.function)")
            }
            .navigationTitle("تعلم الأجهزة")
        }
    }

    // MARK: - الإعدادات

    private var settingsTab: some View {
        NavigationStack {
            List {
                Toggle("ترجمة النداءات إلى العربية", isOn: $sim.translateCallouts)
                    .accessibilityHint("يقرأ النداء الإنجليزي ثم معناه بالعربية. أطفئه عندما تتمكن من الإنجليزية")
                Toggle("الأصوات والنداءات", isOn: $sim.soundOn)
                    .onChange(of: sim.soundOn) { _, on in
                        SoundEngine.shared.enabled = on
                        if !on { SoundEngine.shared.stopEngineSound() }
                    }
                Section("سرعة النطق") {
                    Text("سرعة نطق النداءات: \(Int(speechRate * 100)) بالمئة")
                        .accessibilityLabel("سرعة نطق النداءات الحالية \(Int(speechRate * 100)) بالمئة")
                    Slider(value: $speechRate, in: 0.8...2.0, step: 0.1)
                        .accessibilityLabel("منزلق سرعة النطق")
                        .accessibilityValue("\(Int(speechRate * 100)) بالمئة")
                        .accessibilityHint("اسحب لأعلى للإسراع ولأسفل للإبطاء، ويطبق فوراً ويحفظ")
                        .onChange(of: speechRate) { _, v in
                            SoundEngine.shared.speechRateFactor = v
                        }
                    HStack {
                        Button("أبطأ") {
                            speechRate = max(0.8, speechRate - 0.1)
                            SoundEngine.shared.speechRateFactor = speechRate
                            SoundEngine.shared.previewSpeechRate()
                        }
                        .accessibilityHint("ينقص سرعة النطق 10 بالمئة ويسمعك مثالاً")
                        Spacer()
                        Button("أسرع") {
                            speechRate = min(2.0, speechRate + 0.1)
                            SoundEngine.shared.speechRateFactor = speechRate
                            SoundEngine.shared.previewSpeechRate()
                        }
                        .accessibilityHint("يزيد سرعة النطق 10 بالمئة ويسمعك مثالاً")
                    }
                    Button("اسمع مثالاً على السرعة") { SoundEngine.shared.previewSpeechRate() }
                        .accessibilityHint("يقرأ نداء إقلاع بالإنجليزية ثم بالعربية بالسرعة الحالية")
                }
                Section("شكر ومصادر الصوت") {
                    Text("صوت المحرك الحقيقي: تسجيل A320 من داخل الطائرة بقلم George Papargyris، برخصة CC BY 4.0 عبر Freesound، قصصنا منه مقطعاً نظيفاً بلا إعلانات طاقم أو أصوات ركاب وعالجناه بمعادل صوت لمنظور غرفة القيادة. بقية الأصوات مولدة برمجياً.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section {
                    Text("محاكي صوتي مبسط واقعي الإحساس، ليس محاكي تدريب معتمداً. إعداد سعود العريفي.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("الإعدادات")
        }
    }
}

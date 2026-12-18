import Foundation

struct Instrument: Identifiable {
    let id = UUID()
    let english: String
    let pronunciation: String
    let arabic: String
    let function: String
}

let instruments: [Instrument] = [
    Instrument(english: "Throttle", pronunciation: "ثروتل", arabic: "الخانق",
               function: "يتحكم بقوة المحركات. ادفعه للأمام لتزيد السرعة، واسحبه للخلف لتخففها."),
    Instrument(english: "Altitude", pronunciation: "ألتيتيود", arabic: "الارتفاع",
               function: "ارتفاع الطائرة بالأقدام فوق سطح البحر."),
    Instrument(english: "Heading", pronunciation: "هيدنق", arabic: "الاتجاه",
               function: "اتجاه مقدمة الطائرة بالدرجات: الشمال صفر، الشرق 90، الجنوب 180، الغرب 270."),
    Instrument(english: "Airspeed", pronunciation: "إيرسبيد", arabic: "السرعة الجوية",
               function: "سرعة الطائرة بالنسبة للهواء بالعقدة."),
    Instrument(english: "Vertical Speed", pronunciation: "فيرتيكال سبيد", arabic: "معدل الصعود والنزول",
               function: "كم قدماً تصعد أو تنزل الطائرة كل دقيقة."),
    Instrument(english: "Flaps", pronunciation: "فلابس", arabic: "القلابات",
               function: "أسطح بجناح الطائرة تزيد الرفع عند السرعات المنخفضة في الإقلاع والهبوط."),
    Instrument(english: "Landing Gear", pronunciation: "لاندنق قير", arabic: "عجلات الهبوط",
               function: "تنزل قبل الهبوط وترفع بعد الإقلاع لتقليل المقاومة."),
    Instrument(english: "Autopilot", pronunciation: "أوتوبايلوت", arabic: "الطيار الآلي",
               function: "يثبت الاتجاه والارتفاع والسرعة المستهدفة تلقائياً."),
    Instrument(english: "Pitch", pronunciation: "بيتش", arabic: "ميل المقدمة",
               function: "رفع مقدمة الطائرة أو خفضها، ويتحكم بالصعود والنزول."),
    Instrument(english: "V1", pronunciation: "في ون", arabic: "سرعة القرار",
               function: "بعدها لا يلغى الإقلاع مهما حدث، لأن المدرج لا يكفي للوقوف."),
    Instrument(english: "Rotate", pronunciation: "روتيت", arabic: "ارفع المقدمة",
               function: "النداء عند سرعة الرفع لبدء الإقلاع عن المدرج."),
    Instrument(english: "Retard", pronunciation: "ريتارد", arabic: "خفف الخانق",
               function: "نداء الطائرة قبل اللمس لتخفيف قوة المحركات إلى الصفر."),
    Instrument(english: "Stall", pronunciation: "ستول", arabic: "الانهيار",
               function: "فقدان الرفع بسبب بطء السرعة، وعلاجه زيادة الخانق وخفض المقدمة."),
    Instrument(english: "ILS", pronunciation: "آي إل إس", arabic: "نظام الهبوط الآلي",
               function: "إشارات أرضية ترشد الطائرة لمحور المدرج ومسار النزول الصحيح."),
    Instrument(english: "Checklist", pronunciation: "تشيك ليست", arabic: "قائمة الفحص",
               function: "خطوات إلزامية قبل كل مرحلة حتى لا ينسى الطيار شيئاً."),
    Instrument(english: "Cleared for Takeoff", pronunciation: "كليرد فور تيك أوف", arabic: "مصرح بالإقلاع",
               function: "إذن برج المراقبة ببدء الإقلاع من المدرج.")
]

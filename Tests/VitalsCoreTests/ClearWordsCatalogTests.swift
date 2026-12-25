import Foundation
import Testing

/// The words the screens lost on 25 December 2026 (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, section 2). Three first-time users
/// could not say what the old ones meant, so every reading has one plain name now: Recovery for the hill, Energy for the sky, You today for
/// the person, Steps, Body age, Details for the sheet, and "your usual" for what a day is compared with.
///
/// This suite keeps the old words from coming back, one entry at a time, on the screens a new user meets (`areas`), in both languages:
/// - words that are gone altogether (`retiredEnglish`, `retiredChinese`);
/// - the weather's words where the value does not say that they stand for energy (the plan's 2.3: a picture word always comes with its meaning);
/// - "age", "years", "younger" and "older" said of the person in the picture (2.2: they belong to body age, a different reading that moves over
///   months; the two were mixed up by everybody who saw both).
///
/// The code side is held by the types: every surface reads its words from the same entries (`OneNameTests` in AppPresentationTests compares them).
@Suite("The words of a clear first minute")
struct ClearWordsCatalogTests {

    /// Settings, the paywall, the locked Home and the notifications keep their words until after 15 January 2027 (the plan's 2.4).
    static let areas = ["home.", "detail.", "scene.", "focus.", "landing.", "onboarding.start.", "onboarding.tour.", "onboarding.finale."]

    /// Regular expressions, without regard to case.
    static let retiredEnglish = [
        "\\bnotebook\\b", "\\bresistance\\b", "\\bstrained\\b", "\\bfully recovered\\b", "\\bplenty of energy\\b", "\\bsteady\\b",
        // Go, Care and Recover as the name of a slope ("Uphill · Care"), not inside a sentence ("while you recover").
        "(?:^|[·,:] ?)(?:go|care|recover)$",
        "\\bday so far\\b", "\\btoday's road\\b", "\\bsketch", "\\bhillside\\b", "\\bcalibrat", "\\bbaselines?\\b", "\\bwhat comes when\\b",
        "\\bhonest\\b", "\\bchild's\\b", "\\bgrown-up", "\\bold-timer", "\\bpeers\\b", "\\blikely range\\b", "\\bhidden for privacy\\b",
        "\\bcheck-in\\b", "\\btill the page is full\\b", "\\byour (?:own )?normal\\b",
        // The person in the picture is "the person" or "you": beside numbers, "figure" was read as a number.
        "\\bfigures?\\b", "\\bhikers?\\b",
        // One word for one thing to do: "tap".
        "\\btouch",
    ]
    static let retiredChinese = [
        "笔记本", "阻力", "吃力", "完全恢复", "精力充沛", "平稳", "稳着来", "悠着点", "放开走", "歇一歇", "今天走到哪", "今天的路", "线稿", "草稿",
        "山坡", "校准", "基线", "常态", "什么时候有什么", "老实", "诚实", "小孩的一天", "大人的一天", "老人的一天", "同龄人", "可能的区间", "隐私",
        "打卡", "读到这一页",
    ]
    /// The letters that stood under the week's heads.
    static let retiredLetters = ["C", "G", "O", "小", "大", "老"]

    /// Entries that may keep one retired word, with the reason.
    static let exemptions: [String: (word: String, reason: String)] = [
        "detail.firstRun.needs.watch": ("山坡", "names the hill in the picture beside the sky and the person (the plan's 3.1), not the picture"),
        "detail.firstRun.needs.weeks": ("山坡", "names the hill in the picture (the plan's 3.1), not the picture"),
    ]

    /// The sky's words, and what a value that uses one has to say too.
    static let skyEnglish = "^clear$|\\bclear (?:sky|until|for the rest)\\b|\\bthen clear\\b|\\bcloudy\\b|\\bclouds\\b|\\brain"
    static let skyChinese = "晴|多云|雨"

    /// The words of an age, and the entries that speak of the person in the picture.
    static let ageEnglish = "\\bages?\\b|\\byears?\\b|\\byoung(?:er)?\\b|\\bolder\\b"
    static let ageChinese = "年龄|年轻|岁"
    static let personKeys = ["figureAge", "scene.answer.you", "scene.key.you", "scene.sample.person"]

    static func matches(_ value: String, _ pattern: String) -> Bool {
        value.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// What is wrong with one value (empty: nothing).
    static func problems(key: String, value: String) -> [String] {
        guard areas.contains(where: key.hasPrefix) else { return [] }
        var found: [String] = []
        let spared: String? = exemptions[key]?.word
        for pattern in retiredEnglish where matches(value, pattern) {
            found.append("\(key): \"\(value)\" says a retired word (\(pattern))")
        }
        for word in retiredChinese where word != spared && value.contains(word) {
            found.append("\(key): \"\(value)\" says a retired word (\(word))")
        }
        if retiredLetters.contains(value) {
            found.append("\(key): \"\(value)\" is one of the letters that stood under the heads")
        }
        if matches(value, skyEnglish), !matches(value, "\\benergy\\b") {
            found.append("\(key): \"\(value)\" names the sky without the energy it stands for")
        }
        if matches(value, skyChinese), !value.contains("精力") {
            found.append("\(key): \"\(value)\" names the sky without the energy it stands for")
        }
        if personKeys.contains(where: key.contains) {
            // The line that says how the two readings differ names the other one.
            let own: String = value
                .replacingOccurrences(of: "body age", with: "", options: .caseInsensitive)
                .replacingOccurrences(of: "身体年龄", with: "")
            if matches(own, ageEnglish) || matches(own, ageChinese) {
                found.append("\(key): \"\(value)\" gives the person in the picture an age")
            }
        }
        return found
    }

    /// The values as they stood before the pass, and what may stay.
    @Test("The rules have teeth: every old value is caught, and the plain words beside them are not")
    func rulesHaveTeeth() {
        let old: [(key: String, value: String)] = [
            ("home.notebook.title", "Notebook"), ("home.notebook.title", "笔记本"), ("scene.notebook.handle", "Swipe up for the Notebook"),
            ("onboarding.tour.slope.title", "The slope is today's resistance"), ("onboarding.tour.slope.title", "坡度是今天的阻力"),
            ("detail.slope.tier.go", "Go"), ("home.slope.title.care", "Uphill · Care"), ("home.slope.title.recover", "Very steep · Recover"),
            ("detail.slope.tier.steady", "Steady"), ("detail.slope.tier.care", "悠着点"), ("home.slope.title.recover", "很陡的坡 · 歇一歇"),
            ("home.notebook.recovery.care", "A bit strained"), ("home.notebook.recovery.go", "Fully recovered"),
            ("home.notebook.recovery.recover", "很吃力"), ("home.energy.band.high", "Plenty of energy"), ("home.energy.band.high", "精力充沛"),
            ("home.entry.road.label", "Day so far"), ("home.entry.road.label", "今天走到哪"),
            ("home.road.title %lld", "%lld%% of today's road"), ("home.road.title %lld", "今天的路走了 %lld%%"),
            ("onboarding.finale.title", "The first weeks are a sketch"), ("onboarding.finale.title", "前几周会是线稿"),
            ("detail.firstRun.title", "Your first hillside arrives after tomorrow morning's data"),
            ("detail.firstRun.title", "明早的数据到了，第一幅山坡就会出现"),
            ("onboarding.finale.weeks.stamp", "While calibrating"), ("onboarding.finale.weeks.stamp", "校准期间"),
            ("detail.firstRun.when.month.body", "The slope is drawn against your own normal."),
            ("detail.firstRun.when.month.body", "坡度按你自己的常态来画。"),
            ("detail.firstRun.when", "What comes when"), ("onboarding.finale.lead", "An honest \"not yet\", not an error"),
            ("home.figureAge.child", "A child's day"), ("home.figureAge.middle", "A grown-up's day"), ("home.figureAge.old", "老人的一天"),
            ("home.bodyAge.onPar", "On par with your peers"), ("home.bodyAge.onPar", "与同龄人持平"),
            ("detail.legend.likelyRange", "Likely range"), ("detail.legend.likelyRange", "可能的区间"),
            ("scene.checkIn.title", "Check-in"), ("scene.checkIn.title", "打卡"),
            ("focus.reading.title", "Read till the page is full"), ("focus.reading.title", "读到这一页写满"),
            ("detail.energy.lead.reported", "From your answer. The figure walks with this energy until it expires."),
            ("scene.answer.hint", "Touch the road, the sky or the person"),
            ("detail.figureAge.letter.child", "C"), ("detail.figureAge.letter.old", "老"),
            ("detail.weather.word.clear", "Clear"), ("home.weather.until.clear %@", "Clear until %@"), ("home.weather.until.rain %@", "有雨到 %@"),
            ("detail.weather.then.cloudy", "Then cloudy"), ("scene.example.day.steepRain", "Steep, rainy day"),
            ("home.figureAge.old", "Older than your age today"), ("scene.answer.you.old", "今天的你老了几岁"),
            ("detail.figureAge.how", "It says how old you are in years."),
        ]
        for (key, value) in old {
            #expect(!Self.problems(key: key, value: value).isEmpty, "\(key): \"\(value)\" is not caught")
        }

        let plain: [(key: String, value: String)] = [
            ("scene.answer.sky.until.high %@", "Clear sky: high energy until about %@"), ("scene.answer.sky.rest.low", "下雨：今天接下来精力都偏低"),
            ("detail.slope.how %lld %lld", "Recovery only changes after a clear, lasting shift."),
            ("home.energy.heldBack", "Medium at most today, while you recover"), ("scene.key.hill.normal", "Normal"),
            ("home.figureAge.look.old", "Looking old"), ("home.figureAge.look.old", "有点显老"), ("home.figureAge.look.child", "像个小孩"),
            ("detail.figureAge.how", "This is about last night. Body age moves over months."), ("detail.figureAge.how", "身体年龄几个月才变一点。"),
            ("detail.bodyAge.younger %lld %lld", "%1$lld years younger than your real age, %2$lld"), ("detail.section.how", "How it's figured"),
            ("settings.vo2.title", "VO₂ max calibration"), ("detail.firstRun.needs.weeks", "在那之前，山坡先画成虚线。"),
        ]
        for (key, value) in plain {
            #expect(Self.problems(key: key, value: value).isEmpty, "\(Self.problems(key: key, value: value))")
        }
    }

    @Test("The catalogue: no retired word on the screens a new user meets, the sky always says energy, and only body age is an age")
    func catalogueSaysThePlainWords() throws {
        let entries: [StringCatalogFile.Entry] = try UIStringCatalogTests.catalog().semanticEntries
        #expect(entries.contains { entry in Self.areas.contains(where: entry.key.hasPrefix) })
        for entry in entries {
            for unit in [entry.en, entry.zhHans] {
                let found: [String] = Self.problems(key: entry.key, value: unit?.value ?? "")
                #expect(found.isEmpty, "\(found)")
            }
        }
    }

    /// The one rule for the whole catalogue, Settings and the shortcuts' sentences with it.
    @Test("What the person walks on is the hill, wherever the app speaks of it, never the slope")
    func hillNotSlope() throws {
        #expect(Self.matches("The steeper the slope, the shorter the reading", Self.slope))
        for entry in try UIStringCatalogTests.catalog().entries.values {
            #expect(!Self.matches(entry.en?.value ?? "", Self.slope), "\(entry.key)")
        }
    }

    static let slope = "\\bslopes?\\b"
}

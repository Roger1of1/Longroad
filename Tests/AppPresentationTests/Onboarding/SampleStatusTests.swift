import Foundation
import Testing
@testable import AppPresentation

/// What the headline over the sample day says while the person's own first picture is on its way (`SampleStatus`, D-UI-25;
/// `docs/plans/2026-12-24-clear-first-minute.md`, 3.2 and 3.12 c): every case of the probe's outlook under every state of Home, the
/// rule, the links and the words, in both languages. Runs on Linux too.
@Suite("The sample's status: where the person's own day is")
struct SampleStatusTests {

    typealias Outlook = FirstPictureOutlook

    static func history(_ lastNight: Outlook.LastNight, reading: Outlook.Reading) -> Outlook {
        .history(Outlook.History(scoredNights: 19, reading: reading, second: .nightsToGo(9), lastNight: lastNight))
    }

    static let reading: Outlook.Reading = .inProgress(fill: 0.4)

    static func status(
        chrome: SceneChromeState = .firstRun(.waitingForFirstScore), outlook: Outlook?, fill: Double? = nil, asked: Bool = true
    ) -> SampleStatus? {
        SampleStatus.make(isHealthAsked: asked, chrome: chrome, outlook: outlook, fill: fill)
    }

    @Test("Until Health is asked for nothing is on its way, whatever else is known: no status at all")
    func notAsked() {
        let chromes: [SceneChromeState] = [
            .firstRun(.fetchingHistory), .firstRun(.waitingForFirstScore), .setup(.completeProfileInHealth), .notice(.startFailed),
            .trialEndingSoon, .empty,
        ]
        for chrome in chromes {
            #expect(Self.status(chrome: chrome, outlook: Self.history(.scored, reading: .done), fill: 0.5, asked: false) == nil, "\(chrome)")
        }
    }

    @Test("Every outlook, while the history is being read and once it is")
    func outlooks() {
        struct Row {
            let outlook: Outlook?
            let whileReading: SampleStatus
            let afterReading: SampleStatus
        }
        let drawing = SampleStatus.drawing(progress: 0.4)
        let rows: [Row] = [
            // Nothing is known: the reading is all there is to say.
            Row(outlook: nil, whileReading: drawing, afterReading: .drawing(progress: nil)),
            Row(outlook: .checking, whileReading: drawing, afterReading: .drawing(progress: nil)),
            // No night, or none from last night: said at once. A rule that fills up would promise a picture today.
            Row(outlook: .noHistory, whileReading: .noNights, afterReading: .noNights),
            Row(outlook: Self.history(.none, reading: Self.reading), whileReading: .tomorrow, afterReading: .tomorrow),
            Row(outlook: Self.history(.incomplete, reading: Self.reading), whileReading: .tomorrow, afterReading: .tomorrow),
            Row(outlook: Self.history(.none, reading: .done), whileReading: .tomorrow, afterReading: .tomorrow),
            // Last night is on record: drawing while anything is still read, then today.
            Row(outlook: Self.history(.scored, reading: Self.reading), whileReading: drawing, afterReading: .drawing(progress: nil)),
            Row(outlook: Self.history(.scored, reading: .done), whileReading: drawing, afterReading: .today),
        ]
        for row in rows {
            let during = Self.status(chrome: .firstRun(.fetchingHistory), outlook: row.outlook, fill: 0.4)
            let after = Self.status(chrome: .firstRun(.waitingForFirstScore), outlook: row.outlook)
            #expect(during == row.whileReading, "\(String(describing: row.outlook)), reading: \(String(describing: during))")
            #expect(after == row.afterReading, "\(String(describing: row.outlook)), read: \(String(describing: after))")
        }
    }

    @Test("What Home says in any state comes first: a notice, something only the person can do, the trial's last day")
    func homesOwnWords() {
        let outlooks: [Outlook?] = [nil, .checking, .noHistory, Self.history(.scored, reading: .done), Self.history(.none, reading: Self.reading)]
        for outlook in outlooks {
            for notice in [SceneNotice.startFailed, .endFailed, .ratingNotSaved] {
                #expect(Self.status(chrome: .notice(notice), outlook: outlook) == .notice(notice))
            }
            for prompt in [SetupPrompt.connectWhoop, .reconnectWhoop] {
                #expect(Self.status(chrome: .setup(prompt), outlook: outlook) == .setup(prompt))
            }
            #expect(Self.status(chrome: .trialEndingSoon, outlook: outlook) == .trialEndingSoon)
        }
        // A sentence of the person's own, or nothing: the outlook decides, as in the first run.
        for chrome in [SceneChromeState.subtitle("Take a walk"), .empty] {
            #expect(Self.status(chrome: chrome, outlook: Self.history(.scored, reading: .done)) == .today, "\(chrome)")
            #expect(Self.status(chrome: chrome, outlook: nil) == .drawing(progress: nil), "\(chrome)")
        }
    }

    /// Until 25 December 2026 this sentence came first in every state, and a person who had refused Apple's sheet read it for ever:
    /// HealthKit gives a refused birthday as one that is not set.
    @Test("The birthday and the sex are asked for only beside nights: without one, no nights found; while still looking, drawing")
    func profile() {
        let chrome = SceneChromeState.setup(.completeProfileInHealth)
        let asked = SampleStatus.setup(.completeProfileInHealth)
        #expect(Self.status(chrome: chrome, outlook: .noHistory) == .noNights, "refused everything, or a phone with nothing in Health")
        #expect(Self.status(chrome: chrome, outlook: .noHistory)?.offersNeeds == true, "with the way to what is needed")
        #expect(Self.status(chrome: chrome, outlook: .checking) == .drawing(progress: nil), "nothing to flash by")
        for lastNight in [Outlook.LastNight.scored, .incomplete, .none] {
            for reading in [Self.reading, .done] {
                #expect(Self.status(chrome: chrome, outlook: Self.history(lastNight, reading: reading)) == asked, "\(lastNight), \(reading)")
            }
        }
        #expect(Self.status(chrome: chrome, outlook: nil) == asked, "nights from WHOOP: the probe reads none")
    }

    /// Every status there is, with the English and the Chinese a person reads.
    static let words: [(status: SampleStatus, english: String, chinese: String)] = [
        (.drawing(progress: 0.4), "Drawing your own day now", "正在画你自己的这一天"),
        (.today, "Your own day comes today", "你自己的那张，今天就到"),
        (.tomorrow, "Wear your watch tonight. Your own day comes tomorrow", "今晚戴着表睡，明早就有你自己的"),
        (.noNights, "No nights found yet", "还没找到夜里的记录"),
        (.setup(.completeProfileInHealth), "Add your birthday and sex in Health", "去健康 app 填一下生日和性别"),
        (.setup(.connectWhoop), "Connect WHOOP", "连接 WHOOP"),
        (.setup(.reconnectWhoop), "Reconnect WHOOP", "重新连接 WHOOP"),
        (.notice(.startFailed), "Couldn't start. Try again in a moment.", "没能开始，稍后再试"),
        (.notice(.endFailed), "Couldn't end. Try again in a moment.", "没能结束，稍后再试"),
        (.notice(.ratingNotSaved), "Your rating wasn't saved", "自评没记上"),
        (.trialEndingSoon, "Your free trial ends within a day", "免费试用将在一天内结束"),
    ]

    @Test("The rule stands only under the reading, the link only where there are no nights, a touch goes where the words send it")
    func parts() {
        for (status, _, _) in Self.words {
            #expect((status.progress != nil) == (status == .drawing(progress: 0.4)), "\(status)")
            #expect(status.offersNeeds == (status == .noNights), "\(status)")
            let destination: SampleStatus.Destination? = switch status {
            case .setup: .setup
            case .trialEndingSoon: .paywall
            default: nil
            }
            #expect(status.destination == destination, "\(status)")
        }
        #expect(SampleStatus.drawing(progress: nil).progress == nil, "nobody knows how far: no rule, the sentence alone")
    }

    @Test("The words, from the catalogue in both languages; no minutes, no number and no word of the old lessons")
    func catalogue() {
        let catalogue = CatalogText.shared
        for (status, english, chinese) in Self.words {
            #expect(catalogue.value(status.key, .english) == english, "\(status)")
            #expect(catalogue.value(status.key, .chinese) == chinese, "\(status)")
        }
        #expect(SampleStatus.drawing(progress: nil).key == SampleStatus.drawing(progress: 0.4).key)
        for text in Self.words.flatMap({ [$0.english, $0.chinese] }) {
            #expect(text.rangeOfCharacter(from: .decimalDigits) == nil, "\(text)")
            for word in ["minute", "分钟", "hillside", "山坡", "sketch", "线稿", "calibrat", "校准", "baseline", "基线"] {
                #expect(!text.lowercased().contains(word), "\(text)")
            }
        }
    }
}

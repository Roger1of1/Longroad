import Foundation
import Testing
@testable import AppPresentation

/// What the scene Home's sample day shows in each place and mode (`SampleHomePlan`, D-UI-25 and D-UI-29;
/// `docs/plans/2026-12-24-clear-first-minute.md`, 3.1, 3.2 and 3.9, and `docs/plans/2026-12-25-coast-and-pages.md`, 8.2). Until later on
/// 25 December 2026 the first screen and Home offered the three days too, with "Try another day", and this suite pinned how they came and
/// went; until the day after, Home's two buttons stood in a card while their own day was on its way, and Settings in the header (D-UI-30).
/// Runs on Linux too.
@Suite("The sample day's page: opening, looking, waiting, trying")
struct SampleHomePlanTests {

    static let statuses: [SampleStatus] = [
        .drawing(progress: nil), .drawing(progress: 0.5), .today, .tomorrow, .noNights, .setup(.completeProfileInHealth),
        .notice(.startFailed), .trialEndingSoon,
    ]

    @Test("One day is drawn, Rested: a day it is good to open on")
    func oneDay() {
        #expect(SampleHomePlan.firstDay == .rested && SampleDay.allCases == [.rested, .usual, .wornOut])
    }

    @Test("The first screen: what the app is, two buttons, nothing in the header, and no day to choose")
    func opening() {
        #expect(SampleHomePlan.make(place: .firstLaunch) == SampleHomePlan(
            headline: .opening, marked: nil, buttons: .start, showsDetails: false
        ))
    }

    @Test("Look around: Home with the day's own sentence, Details, and \"Use my data\" alone; no status, for nothing is on its way")
    func looking() {
        #expect(SampleHomePlan.make(place: .home) == SampleHomePlan(
            headline: .sentence, marked: nil, buttons: .useMyData, showsDetails: true
        ))
    }

    @Test("Waiting: where their own day is stands as the headline, and no card at the foot: Home's own marks stand there")
    func waiting() {
        for status in Self.statuses {
            #expect(SampleHomePlan.make(place: .home, status: status) == SampleHomePlan(
                headline: .status(status), marked: nil, buttons: nil, showsDetails: true
            ), "\(status)")
        }
    }

    @Test("How it works, from Settings: three days to try over Close alone, the drawn one marked; each one taken says what it means")
    func fromSettings() {
        #expect(SampleHomePlan.make(place: .settings) == SampleHomePlan(
            headline: .opening, marked: .rested, buttons: .close, showsDetails: false
        ))
        for day in SampleDay.allCases {
            #expect(SampleHomePlan.make(place: .settings, taken: day) == SampleHomePlan(
                headline: .meaning(day), marked: day, buttons: .close, showsDetails: false
            ), "\(day)")
        }
    }

    @Test("The days are offered in How it works alone, and only Home speaks of the person's own day")
    func apart() {
        for place in SampleHomePlan.Place.allCases {
            #expect(SampleHomePlan.make(place: place).offersDays == (place == .settings), "\(place)")
            if place != .home {
                #expect(SampleHomePlan.make(place: place, status: .today) == SampleHomePlan.make(place: place), "\(place)")
                #expect(!SampleHomePlan.make(place: place).showsDetails, "nothing leads away from it: \(place)")
            }
        }
    }

    @Test("The days' words, from the catalogue in both languages")
    func words() {
        let catalogue = CatalogText.shared
        let english: [SampleDay: [String]] = [
            .rested: ["Rested", "Good recovery, easy hill. High energy, clear sky", "The person is you: like a kid today"],
            .usual: ["Usual", "Normal recovery, flat road. Medium energy, clouds", "The person is you: your usual self"],
            .wornOut: ["Worn out", "Low recovery, steep hill. Low energy, rain", "The person is you: looking old today"],
        ]
        let chinese: [SampleDay: [String]] = [
            .rested: ["歇够了", "恢复得好，路就好走；精力足，天就晴", "小人就是你：今天像个小孩"],
            .usual: ["和平常一样", "恢复正常，路就平；精力一般，云就多", "小人就是你：和平常一样"],
            .wornOut: ["累着了", "恢复不够，坡就陡；精力不足，就下雨", "小人就是你：今天有点显老"],
        ]
        for day in SampleDay.allCases {
            let keys = [day.titleKey, day.meaningKey, day.personKey]
            #expect(keys.compactMap { catalogue.value($0, .english) } == english[day], "\(day)")
            #expect(keys.compactMap { catalogue.value($0, .chinese) } == chinese[day], "\(day)")
        }
        #expect(catalogue.value("scene.sample.prompt", .english) == "Tap one. The picture changes.")
        #expect(catalogue.value("scene.sample.prompt", .chinese) == "点一个，画面会跟着变")
    }
}

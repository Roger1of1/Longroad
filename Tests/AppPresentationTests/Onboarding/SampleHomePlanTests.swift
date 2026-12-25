import Foundation
import Testing
@testable import AppPresentation

/// What the scene Home's sample day shows in each place and mode (`SampleHomePlan`, D-UI-25;
/// `docs/plans/2026-12-24-clear-first-minute.md`, 3.1, 3.2, 3.9, 3.10 f and 3.12 b to e). Runs on Linux too.
@Suite("The sample day's page: choosing, looking, waiting")
struct SampleHomePlanTests {

    static let statuses: [SampleStatus] = [
        .drawing(progress: nil), .drawing(progress: 0.5), .today, .tomorrow, .noNights, .setup(.completeProfileInHealth),
        .notice(.startFailed), .trialEndingSoon,
    ]

    static func plan(_ place: SampleHomePlan.Place, _ choice: SampleChoice = SampleChoice(), status: SampleStatus? = nil) -> SampleHomePlan {
        SampleHomePlan.make(place: place, choice: choice, status: status)
    }

    static func taken(_ day: SampleDay, whileWaiting: Bool = false) -> SampleChoice {
        var choice = SampleChoice()
        choice.take(day, whileWaiting: whileWaiting)
        return choice
    }

    @Test("The first screen: Rested is drawn and marked, over it what the app is; two buttons, and nothing in the header")
    func opening() {
        #expect(SampleChoice().day == .rested && SampleDay.allCases == [.rested, .usual, .wornOut])
        let plan = Self.plan(.firstLaunch)
        #expect(plan == SampleHomePlan(
            headline: .opening, row: .choices(marked: .rested, prompt: .tapOne), buttons: .start(quiet: .lookAround), showsDetails: false,
            showsSettings: false
        ))
    }

    @Test("A touch on a choice draws that day and says what its hill, its sky and its person mean, on Rested too")
    func choosing() {
        for day in SampleDay.allCases {
            let plan = Self.plan(.firstLaunch, Self.taken(day))
            #expect(plan.headline == .meaning(day) && plan.row == .choices(marked: day, prompt: .tapOne), "\(day)")
            #expect(plan.buttons == .start(quiet: .lookAround) && !plan.showsDetails && !plan.showsSettings, "\(day)")
        }
    }

    @Test("Look around: Home with the same day, its own sentence, its readings, Details and Settings; no status, for nothing is on its way")
    func looking() {
        var choice = Self.taken(.wornOut)
        choice.lookAround()
        #expect(choice.day == .wornOut, "the picture stays")
        let plan = Self.plan(.home, choice)
        #expect(plan == SampleHomePlan(
            headline: .sentence, row: .readings, buttons: .start(quiet: .tryAnotherDay), showsDetails: true, showsSettings: true
        ))
        #expect(Self.plan(.home) == plan, "so does a day nobody touched, at the next launch")
    }

    @Test("Try another day: the choices come back with the drawn day's words; look around again puts them away")
    func anotherDay() {
        var choice = SampleChoice()
        choice.tryAnotherDay()
        let back = Self.plan(.home, choice)
        #expect(back == SampleHomePlan(
            headline: .meaning(.rested), row: .choices(marked: .rested, prompt: .tapOne), buttons: .start(quiet: .lookAround),
            showsDetails: false, showsSettings: true
        ))
        choice.take(.usual)
        #expect(Self.plan(.home, choice).headline == .meaning(.usual))
        choice.lookAround()
        #expect(Self.plan(.home, choice).headline == .sentence && choice.day == .usual)
    }

    @Test("Waiting: the status is the headline and stays, the three days are samples to pass the time with, none marked until one is taken")
    func waiting() {
        for status in Self.statuses {
            var choice = Self.taken(.wornOut)
            choice.tryAnotherDay()
            let before = Self.plan(.home, choice, status: status)
            #expect(before == SampleHomePlan(
                headline: .status(status), row: .choices(marked: nil, prompt: .whileYouWait), buttons: .home, showsDetails: true,
                showsSettings: true
            ), "\(status): what was taken before does not mark a choice, and no reading is shown")
            #expect(before.isWaiting)
            choice.take(.usual, whileWaiting: true)
            let after = Self.plan(.home, choice, status: status)
            #expect(after.headline == .status(status) && after.row == .choices(marked: .usual, prompt: .whileYouWait), "\(status)")
        }
        for place in SampleHomePlan.Place.allCases { #expect(!Self.plan(place).isWaiting, "\(place)") }
    }

    @Test("How it works, from Settings: the first screen again, with Close alone")
    func fromSettings() {
        #expect(Self.plan(.settings) == SampleHomePlan(
            headline: .opening, row: .choices(marked: .rested, prompt: .tapOne), buttons: .close, showsDetails: false, showsSettings: false
        ))
        let taken = Self.plan(.settings, Self.taken(.wornOut))
        #expect(taken.headline == .meaning(.wornOut) && taken.buttons == .close)
        // The person's own status is Home's alone: the lesson is the same whenever it is opened.
        #expect(Self.plan(.settings, status: .today) == Self.plan(.settings))
        #expect(Self.plan(.firstLaunch, status: .today) == Self.plan(.firstLaunch))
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
        #expect(catalogue.value(SampleHomePlan.Prompt.tapOne.key, .english) == "Tap one. The picture changes.")
        #expect(catalogue.value(SampleHomePlan.Prompt.whileYouWait.key, .english) == "Samples to look at while you wait")
        #expect(catalogue.value(SampleHomePlan.Prompt.whileYouWait.key, .chinese) == "等的时候，看看几个示例")
    }
}

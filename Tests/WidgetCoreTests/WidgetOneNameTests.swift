import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

/// The app's string catalogue as the widget's tests read it: the widget does not link it (`WidgetCopy`, `WidgetFacts` are `LocalizedCopy`),
/// so what both say is held equal here, straight from `Shared/Localizable.xcstrings`.
enum AppCatalogue {
    /// The value of a key without plural forms.
    static func value(_ key: String, _ language: CopyLanguage) throws -> String {
        let root = (0..<3).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let data = try Data(contentsOf: root.appendingPathComponent("Shared/Localizable.xcstrings"))
        let catalogue = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(catalogue["strings"] as? [String: Any])
        let entry = try #require(strings[key] as? [String: Any], "\(key) is not in the catalogue")
        let localizations = try #require(entry["localizations"] as? [String: Any])
        let unit = (localizations[language == .en ? "en" : "zh-Hans"] as? [String: Any])?["stringUnit"] as? [String: Any]
        return try #require(unit?["value"] as? String, "\(key) has no plain value")
    }
}

/// One reading, one word (D-UI-25; the plan's 2.1): on the same day the widget names energy, recovery and the person with the words of Home and
/// Details. `OneNameTests` holds Home, Details and the pages to one another; this is the widget's side of the same table.
struct WidgetOneNameTests {

    @Test("Energy: by the sky's piece, for the day and until a time, in Home's words")
    func energy() throws {
        let readings: [(name: String, energy: WidgetFacts.Energy)] = [("high", .high), ("medium", .medium), ("low", .low)]
        for (name, energy) in readings {
            let english: String = try AppCatalogue.value("home.energy.band.\(name)", .en)
            let chinese: String = try AppCatalogue.value("home.energy.band.\(name)", .zhHans)
            #expect(WidgetFacts.Picture.energy(energy).en == english)
            #expect(WidgetFacts.Picture.energy(energy).zhHans == chinese)
            #expect(WidgetFacts.Rest.today(energy).en == english + " today")
            #expect(WidgetFacts.Rest.today(energy).zhHans == "今天" + chinese)
            #expect(WidgetFacts.Rest.until(energy).en.hasPrefix(english + " until "))
            #expect(WidgetFacts.Rest.until(energy).zhHans.hasPrefix(chinese))
        }
    }

    @Test("Recovery: in the hill, in the words of Details' card")
    func recovery() throws {
        let readings: [(name: String, recovery: WidgetFacts.Recovery)] = [("go", .good), ("steady", .normal), ("care", .low), ("recover", .veryLow)]
        for (name, recovery) in readings {
            let english: String = try AppCatalogue.value("home.notebook.recovery.\(name)", .en)
            let chinese: String = try AppCatalogue.value("home.notebook.recovery.\(name)", .zhHans)
            #expect(WidgetFacts.Picture.recovery(recovery).en.hasSuffix(": " + english.lowercased()))
            #expect(WidgetFacts.Picture.recovery(recovery).zhHans.hasSuffix("：" + chinese))
        }
    }

    /// The picture does not carry whether the person's usual is still being learned: on such a day Details says so and the widget only that
    /// there is no reading. "Waiting" beside the hill is the widget's own word since Home's row of cells went (D-UI-29); Details' title says
    /// what is waited for.
    @Test("A dashed road: awaited or without a reading, in the words of Details' title and of the hill's sentence")
    func dashedRoad() throws {
        for language in CopyLanguage.allCases {
            #expect(WidgetFacts.Rest.nightAwaited.text(language) == (try AppCatalogue.value("home.slope.wait.lastNight", language)))
            let none: String = WidgetFacts.Picture.noRecovery.text(language)
            #expect(try AppCatalogue.value("scene.answer.hill.none", language).contains(none), "\(none)")
        }
    }

    @Test("An easy day the hill asks for names the recovery as the line at the edge of Home's sheet does")
    func easyDays() throws {
        for (copy, name) in [(WidgetFacts.Rest.easyDayLowRecovery, "low"), (WidgetFacts.Rest.easyDayVeryLowRecovery, "veryLow")] {
            #expect(copy.en.hasPrefix(try AppCatalogue.value("scene.summary.recovery.\(name)", .en)), "\(name)")
            #expect(copy.zhHans.hasPrefix(try AppCatalogue.value("scene.summary.recovery.\(name)", .zhHans)), "\(name)")
        }
    }

    /// Until 25 December 2026 the widget said how many per cent below the usual (D-UI-28).
    @Test("A touch on an easy day after a hard week brings the headline of the page \"Recovery\"")
    func lowRecovery() throws {
        for (copy, name) in [(WidgetFacts.Number.lowRecovery, "low"), (WidgetFacts.Number.veryLowRecovery, "veryLow")] {
            for language in CopyLanguage.allCases {
                #expect(copy.text(language) == (try AppCatalogue.value("detail.slope.answer.\(name)", language)), "\(name)")
            }
        }
    }

    @Test("The still widget's sentence in the gallery: the hill as the tour names it, the person as the sample day does, the sky as energy")
    func gallery() throws {
        for language in CopyLanguage.allCases {
            let sentence: String = WidgetCopy.description.text(language)
            let hill: String = try AppCatalogue.value("onboarding.tour.slope.title", language)
            #expect(sentence.hasPrefix(hill))
            // "The person is you: your usual self".
            let day: String = try AppCatalogue.value("scene.sample.person.usual", language)
            let person: String = String(day.prefix { !":：".contains($0) }).lowercased()
            #expect(sentence.contains(person))
            let energy: String = try AppCatalogue.value("home.notebook.name.energy", language).lowercased()
            #expect(sentence.contains((language == .en ? "the sky is your " : "天空是你的") + energy))
        }
    }

    /// Home rounds a stretch's end to five minutes and says so; the widget gives the minute it is planned for.
    @Test("A focus session: Home's headline without its \"about\"")
    func focusSession() throws {
        for (copy, key) in [(WidgetFacts.Focus.until, "focus.until %@"), (WidgetFacts.Focus.walkUntil, "focus.walk.until %@")] {
            let english: String = try AppCatalogue.value(key, .en)
            let chinese: String = try AppCatalogue.value(key, .zhHans)
            #expect(copy.en == english.replacingOccurrences(of: "about %@", with: "{X}"), "\(english)")
            #expect(copy.zhHans == chinese.replacingOccurrences(of: "大约 %@", with: " {X}"), "\(chinese)")
        }
    }

    @Test("The person: the title of the page \"You today\"")
    func person() throws {
        for (copy, name) in [(WidgetFacts.Why.child, "child"), (WidgetFacts.Why.usualSelf, "middle"), (WidgetFacts.Why.old, "old")] {
            #expect(try copy.en == AppCatalogue.value("home.figureAge.\(name)", .en), "\(name)")
            #expect(try copy.zhHans == AppCatalogue.value("home.figureAge.\(name)", .zhHans), "\(name)")
        }
    }

    /// The gallery's sample says one of Home's own sentences for a walk. The widget does not link `ActionEngine`, so its source is read.
    @Test("The gallery's walk is one of Home's sentences, word for word")
    func sampleWalk() throws {
        let root = (0..<3).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let file = root.appendingPathComponent("Sources/ActionEngine/ActionConstants+Copy.swift")
        let source = try String(contentsOf: file, encoding: .utf8)
        let sample: LocalizedCopy = WidgetFacts.Rest.sampleWalk
        let english: String = sample.en.replacingOccurrences(of: "{M}", with: "{N}")
        let chinese: String = sample.zhHans.replacingOccurrences(of: "{M}", with: "{N}")
        #expect(source.contains("LocalizedCopy(en: \"\(english)\", zhHans: \"\(chinese)\")"), "\(english) / \(chinese)")
    }
}

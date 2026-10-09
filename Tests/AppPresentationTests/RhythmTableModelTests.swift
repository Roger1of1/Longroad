import AppCore
import AppPresentation
import FocusSession
import Foundation
import Testing
import VitalsCore

/// 走动节奏表（阶段 6 Task 7；规格 10.5）：显示值 = 覆盖或规格默认；改一段只改那一段；越界钳到设置范围；恢复默认删那一档的覆盖。
@Suite("走动节奏表模型")
@MainActor
struct RhythmTableModelTests {

    @Test("节奏表：显示值 = 覆盖或规格默认；四档平 → 陡")
    func displayedValuesAreOverrideOrDefault() {
        let settings = FakeSettingsPort()
        settings.preferences.rhythmOverrides.care = Rhythm(readingMinutes: 35, walkingMinutes: 7)
        let model = RhythmTableModel(settings: settings)
        #expect(RhythmTableModel.tiers == [.go, .steady, .care, .recover])
        for tier in RhythmTableModel.tiers where tier != .care {
            #expect(model.rhythm(for: tier) == Rhythm.standard(for: tier), "\(tier)")
            #expect(!model.isOverridden(tier))
        }
        #expect(model.rhythm(for: .care) == Rhythm(readingMinutes: 35, walkingMinutes: 7))
        #expect(model.isOverridden(.care))
        #expect(settings.calls.isEmpty)
    }

    @Test("节奏表：改读段只改读段、改走动只改走动（另一段沿用当前值）；只写那一档")
    func changingOneSegmentKeepsTheOther() {
        let settings = FakeSettingsPort()
        let model = RhythmTableModel(settings: settings)
        let steady = Rhythm.standard(for: .steady)

        model.setReadingMinutes(steady.readingMinutes + 5, for: .steady)
        #expect(settings.preferences.rhythmOverrides.steady == Rhythm(readingMinutes: steady.readingMinutes + 5, walkingMinutes: steady.walkingMinutes))
        #expect(settings.preferences.rhythmOverrides.go == nil && settings.preferences.rhythmOverrides.care == nil)
        #expect(settings.preferences.rhythmOverrides.recover == nil)
        #expect(settings.calls == ["updatePreferences"])

        model.setWalkingMinutes(steady.walkingMinutes + 2, for: .steady)
        #expect(model.rhythm(for: .steady) == Rhythm(readingMinutes: steady.readingMinutes + 5, walkingMinutes: steady.walkingMinutes + 2))
        #expect(settings.calls == ["updatePreferences", "updatePreferences"])

        let recover = Rhythm.standard(for: .recover)
        model.setWalkingMinutes(recover.walkingMinutes + 1, for: .recover)
        #expect(model.rhythm(for: .recover) == Rhythm(readingMinutes: recover.readingMinutes, walkingMinutes: recover.walkingMinutes + 1))
        #expect(model.rhythm(for: .steady) == Rhythm(readingMinutes: steady.readingMinutes + 5, walkingMinutes: steady.walkingMinutes + 2))
    }

    @Test("节奏表：越界钳到设置范围（读段 10–90、走动 1–30）")
    func outOfRangeValuesAreClamped() {
        let settings = FakeSettingsPort()
        let model = RhythmTableModel(settings: settings)
        let reading = AppCoreConstants.Settings.readingMinutesRange
        let walking = AppCoreConstants.Settings.walkingMinutesRange
        #expect(model.readingRange == reading && model.walkingRange == walking)

        model.setReadingMinutes(reading.upperBound + 40, for: .go)
        #expect(model.rhythm(for: .go).readingMinutes == reading.upperBound)
        model.setReadingMinutes(0, for: .go)
        #expect(model.rhythm(for: .go).readingMinutes == reading.lowerBound)
        model.setWalkingMinutes(-3, for: .go)
        #expect(model.rhythm(for: .go).walkingMinutes == walking.lowerBound)
        model.setWalkingMinutes(walking.upperBound + 1, for: .go)
        #expect(model.rhythm(for: .go).walkingMinutes == walking.upperBound)
    }

    @Test("节奏表：值没变不写；恢复默认删那一档的覆盖（只删那一档、没有覆盖时不写）")
    func restoreDefaultRemovesOnlyThatOverride() {
        let settings = FakeSettingsPort()
        settings.preferences.rhythmOverrides.go = Rhythm(readingMinutes: 45, walkingMinutes: 6)
        settings.preferences.rhythmOverrides.care = Rhythm(readingMinutes: 20, walkingMinutes: 12)
        let model = RhythmTableModel(settings: settings)

        model.setReadingMinutes(45, for: .go)
        #expect(settings.calls.isEmpty, "值没变不写")

        model.resetToDefault(.go)
        #expect(settings.preferences.rhythmOverrides.go == nil)
        #expect(!model.isOverridden(.go))
        #expect(model.rhythm(for: .go) == Rhythm.standard(for: .go))
        #expect(settings.preferences.rhythmOverrides.care == Rhythm(readingMinutes: 20, walkingMinutes: 12), "别的档不动")
        #expect(settings.calls == ["updatePreferences"])

        model.resetToDefault(.go)
        model.resetToDefault(.steady)
        #expect(settings.calls == ["updatePreferences"], "没有覆盖时不写")
    }
}

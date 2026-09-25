import AppCore
import Foundation
import SceneEngine
import Storage
import Testing
@testable import WidgetCore

/// 设置里「隐藏年龄行」开着时，组件上点小人不出年龄行（规格 10.2「设置里可隐藏」）。
@Suite("组件读「隐藏年龄行」")
struct AgeLinePreferenceTests {

    @Test("与主 app 同一份偏好：AppPreferences 存进 App Group 的，组件读得出来；没存过或解不开按不隐藏")
    func readsTheAppsPreference() {
        let defaults = Fixture.makeDefaults()
        #expect(!AgeLinePreference.hidesAgeLine(in: defaults), "没存过")

        AppPreferences(hidesAgeLine: true).save(to: SharedDefaults(defaults))
        #expect(AgeLinePreference.hidesAgeLine(in: defaults))

        AppPreferences(hidesAgeLine: false, selfRatingEnabled: false).save(to: SharedDefaults(defaults))
        #expect(!AgeLinePreference.hidesAgeLine(in: defaults))

        defaults.set(Data("not json".utf8), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        #expect(!AgeLinePreference.hidesAgeLine(in: defaults), "解不开按默认（不隐藏），与 AppPreferences.load 同一取舍")
        #expect(WidgetCoreConstants.Defaults.appPreferencesKey == AppCoreConstants.Settings.preferencesDefaultsKey)
    }

    @Test("关闭身体年龄（阶段 7 Task 7）隐含隐藏年龄行：组件读得出来")
    func bodyAgeOptOutHidesAgeLine() {
        let defaults = Fixture.makeDefaults()
        AppPreferences(hidesAgeLine: false, bodyAgeOptOut: true).save(to: SharedDefaults(defaults))
        #expect(AgeLinePreference.hidesAgeLine(in: defaults))
        AppPreferences(hidesAgeLine: false, bodyAgeOptOut: false).save(to: SharedDefaults(defaults))
        #expect(!AgeLinePreference.hidesAgeLine(in: defaults))
    }

    @Test("隐藏时点小人不写标志（ShowAgeLineIntent 经 AgeLineFlag.show）")
    func hiddenTapWritesNoFlag() {
        let defaults = Fixture.makeDefaults()
        AppPreferences(hidesAgeLine: true).save(to: SharedDefaults(defaults))
        AgeLineFlag.show(at: Fixture.at(hour: 10), in: defaults)
        #expect(AgeLineFlag.until(in: defaults) == nil)
    }

    @Test("隐藏时展开不出年龄行：标志与快照里的 ageLineUntil 都忽略，小人上也不叠点击区")
    func hiddenPlanHasNoAgeLine() {
        let now = Fixture.at(hour: 10.1)
        let snapshot = Fixture.snapshot(ageLineUntil: now.addingTimeInterval(2))
        let hidden = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: nil, ageLineFlagUntil: now.addingTimeInterval(3), hidesAgeLine: true,
            now: now, calendar: Fixture.calendar
        )
        #expect(!hidden.entries.isEmpty)
        #expect(hidden.entries.allSatisfy { !$0.showsAgeLine })
        #expect(hidden.entries.allSatisfy { !$0.allowsAgeLineTap })
        #expect(hidden.entries.allSatisfy { $0.caption(maxSubtitleCharacters: 12, language: .zhHans).map { if case .ageLine = $0 { false } else { true } } ?? true })

        let shown = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: nil, ageLineFlagUntil: now.addingTimeInterval(3), hidesAgeLine: false,
            now: now, calendar: Fixture.calendar
        )
        #expect(shown.entries.first?.showsAgeLine == true)
        #expect(shown.entries.first?.allowsAgeLineTap == true)
    }

    @Test("读库编排把设置传给展开：隐藏时条目里没有年龄行")
    func loaderPassesPreference() async throws {
        let now = Fixture.at(hour: 10.1)
        let row = try Fixture.row(Fixture.snapshot())
        let loader = SceneWidgetLoader(
            gate: { .ready },
            open: { FakeSource(snapshotRow: .success(row)) },
            ageLineFlag: { now.addingTimeInterval(3) },
            hidesAgeLine: { true },
            now: { now },
            calendar: Fixture.calendar
        )
        let timeline = await loader.timeline()
        #expect(timeline.entries.first?.placeholder == nil)
        #expect(timeline.entries.allSatisfy { !$0.showsAgeLine && !$0.allowsAgeLineTap })
    }
}

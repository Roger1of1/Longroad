import Foundation
import Testing
@testable import ActionEngine

@Suite("动作库 v1 与源 → 动作映射（规格 8.2、8.3）")
struct ActionLibraryTests {

    /// 规格 8.5 与 7.4 的禁用词（Task 14 的 `ActionCopy.forbiddenWords` 是正式的那份）。
    static let forbiddenWords = ["应该", "必须", "风险", "死亡", "疾病", "你的年龄增加了"]
    /// 各参数最宽的渲染（N 45、X 23:30、M 90）。
    static let widestParameters = ["{N}": "45", "{X}": "23:30", "{M}": "90"]

    @Test("动作库：六条齐、原始值为规格字母、每条 ≥ 2 措辞、节奏与载体与规格 8.2 载体表一致")
    func libraryMatchesSpec() {
        #expect(ActionEngine.version == "1.0.0")
        #expect(ActionEngine.libraryTag == "actions-v1")
        #expect(ActionLibrary.v1.map(\.id) == ActionID.allCases)
        #expect(ActionID.allCases.map(\.rawValue) == ["A", "B", "C", "D", "E", "W"])
        for entry in ActionLibrary.v1 {
            #expect(ActionLibrary.entry(entry.id) == entry)
        }

        // 规格 8.2 载体表（2026-09-18）与 8.3「晚间动作（B、C）由组件 timeline 在 20:00 再渲染一次」。
        let carriers: [(ActionID, ActionCadence, [ActionCarrier])] = [
            (.walk, .daily, [.sessionWalks, .morningLine]),
            (.bedtime, .daily, [.morningLine, .eveningLine]),
            (.extraSleep, .daily, [.morningLine, .eveningLine]),
            (.easyDay, .daily, [.slopeAndRhythm, .morningLine]),
            (.hold, .daily, [.morningLine]),
            (.weeklyAerobic, .weekly, [.weeklyDigest]),
        ]
        #expect(carriers.map(\.0) == ActionID.allCases)
        for (id, cadence, expected) in carriers {
            #expect(ActionLibrary.entry(id).cadence == cadence, "\(id)")
            #expect(ActionLibrary.entry(id).carriers == expected, "\(id)")
        }
        // 组件不放周动作；只有 B / C 有晚间位。
        #expect(ActionLibrary.v1.filter { $0.carriers.contains(.eveningLine) }.map(\.id) == [.bedtime, .extraSleep])
        #expect(ActionLibrary.v1.filter { $0.carriers.contains(.weeklyDigest) }.map(\.id) == [.weeklyAerobic])

        // 每条 ≥ 2 种不同措辞（规格 8.3）；E 的模板只有空行，它的措辞是按被巩固的动作选的巩固句（每个 ≥ 2）。
        for id in ActionID.allCases where id != .hold {
            let templates = ActionLibrary.entry(id).templates
            #expect(templates.count >= 2, "\(id)")
            #expect(Set(templates).count == templates.count, "\(id)")
            #expect(templates.allSatisfy { !$0.isEmpty }, "\(id)")
        }
        #expect(ActionLibrary.entry(.hold).templates == [""])
        #expect(Set(ActionLibrary.consolidation.keys) == [.walk, .bedtime, .extraSleep, .easyDay])
        for (id, lines) in ActionLibrary.consolidation {
            #expect(lines.count >= 2, "\(id)")
            #expect(Set(lines).count == lines.count, "\(id)")
        }

        // 占位符：A 恰有一个 {N}、B 一个 {X}、C 一个 {M}，其余没有。
        let placeholderOf: [ActionID: String] = [.walk: "{N}", .bedtime: "{X}", .extraSleep: "{M}"]
        for entry in ActionLibrary.v1 {
            for template in entry.templates {
                for placeholder in Self.widestParameters.keys {
                    let expected = placeholderOf[entry.id] == placeholder ? 1 : 0
                    #expect(template.components(separatedBy: placeholder).count - 1 == expected, "\(template)")
                }
            }
        }

        // 界面无数字（除代入的参数）、无禁用词、代入最宽参数后 ≤ 12 字（规格 10.6 小号字幕、15「组件文本」）。
        let texts = ActionLibrary.v1.flatMap(\.templates) + ActionLibrary.consolidation.values.flatMap { $0 }
        for text in texts {
            #expect(!text.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }, "\(text)")
            #expect(!Self.forbiddenWords.contains { text.contains($0) }, "\(text)")
            let rendered = Self.widestParameters.reduce(text) { $0.replacingOccurrences(of: $1.key, with: $1.value) }
            #expect(rendered.count <= 12, "\(rendered)")
        }
    }

    @Test("源 → 动作映射与规格 8.3 第一层一致（acute 不映射）")
    func sourceMapping() {
        // 8.3 第一层：步数漂移 → A；入睡偏离 → B；睡眠不足 → C；HRV 带外 → D；VO2 max / 步速变点 → W。
        // 8.1 触发 2、3 是 A 的派生来源（R-A9）；Kiviniemi 与连续高强度是 D 的来源（R-A5、R-A6）；急性只做限制（R-A4）。
        let table: [(TriggerSource, ActionID?)] = [
            (.acute, nil),
            (.stepsDrift, .walk),
            (.behaviorAge, .walk),
            (.microlifeDip, .walk),
            (.lateOnset, .bedtime),
            (.sleepDebt, .extraSleep),
            (.hrvBelowBand, .easyDay),
            (.hrvDailyDrop, .easyDay),
            (.consecutiveHardDays, .easyDay),
            (.aerobicDecline, .weeklyAerobic),
            (.vo2Stale, .weeklyAerobic),
        ]
        #expect(table.map(\.0) == TriggerSource.allCases)
        for (source, action) in table {
            #expect(source.action == action, "\(source)")
        }
        // 每条有来源的动作都是 A–D 或 W；E 没有来源（它是默认）；日动作的来源都不是周源。
        let mapped = Set(TriggerSource.allCases.compactMap(\.action))
        #expect(mapped == [.walk, .bedtime, .extraSleep, .easyDay, .weeklyAerobic])
        for source in TriggerSource.allCases {
            let cadence = source.action.map { ActionLibrary.entry($0).cadence }
            #expect(source.isWeekly == (cadence == .weekly), "\(source)")
        }
    }
}

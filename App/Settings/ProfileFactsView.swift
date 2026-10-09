import AppCore
import AppPresentation
import SwiftUI

/// 读自健康 app 的档案事实（性别、出生年份、经期建模说明；只读）。nil = 还没读过。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 6 只改 body 与私有成员。设置的「You」页与引导的档案步都嵌它：
/// 行是平铺的（`Group`），放进 `Form` 的 `Section` 是三行、放进 `VStack` 是三行竖排。三态的判定在 `ProfileFactsDisplay`
///（还没读过不能说成没填——那会让人去健康 app 找一个其实已经填了的项）。
struct ProfileFactsView: View {
    let facts: HealthProfileFacts?

    var body: some View {
        let display = ProfileFactsDisplay(facts: facts)
        Group {
            LabeledContent("settings.profile.sex") {
                sexText(display.sex)
            }
            LabeledContent("settings.profile.birthYear") {
                birthYearText(display.birthYear)
            }
            if display.showsCycle {
                LabeledContent("settings.profile.cycle") {
                    cycleText(display.cycle)
                }
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.profileFacts)
    }

    @ViewBuilder
    private func sexText(_ fact: ProfileFactsDisplay.Fact<ProfileFactsDisplay.BiologicalSex>) -> some View {
        switch fact {
        case .notRead: Text("settings.profile.notRead")
        case .missing: Text("settings.profile.missing")
        case .value(.female): Text("settings.profile.sex.female")
        case .value(.male): Text("settings.profile.sex.male")
        }
    }

    @ViewBuilder
    private func birthYearText(_ fact: ProfileFactsDisplay.Fact<Int>) -> some View {
        switch fact {
        case .notRead: Text("settings.profile.notRead")
        case .missing: Text("settings.profile.missing")
        case .value(let year): Text(year, format: .number.grouping(.never))
        }
    }

    @ViewBuilder
    private func cycleText(_ modeling: ProfileFactsDisplay.CycleModeling) -> some View {
        switch modeling {
        case .notRead: Text("settings.profile.notRead")
        case .notModeled: Text("settings.profile.cycle.notModeled")
        case .modeled: Text("settings.profile.cycle.modeled")
        }
    }
}

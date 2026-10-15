import AppCore
import AppPresentation
import SwiftUI

/// 读自健康 app 的档案事实（性别、出生年份、经期建模说明；只读）：横线行，名字后面一个小注「from Health」，值在右（出生年份用 Reddit Mono）。
/// 样稿 unlock-settings-methods 的「You」一节与 first-launch 的「About you」一页；设置的「You」页与引导的档案一步共用。nil = 还没读过。
///
/// 三态的判定在 `ProfileFactsDisplay`（还没读过不能说成没填——那会让人去健康 app 找一个其实已经填了的项）。整块是一个容器元素
/// `settings.profileFacts`；每一行读屏当一句读。铺满整页宽（页边栏在横线行里）。
///
/// `showsMarks`：每行在页边栏挂一个记号（性别 `person`、出生年份 `calendar`；引导的「About you」一页，样稿每行一个）。设置的「You」页
/// 在节名上挂一个记号，行上不挂（缺省）。
struct ProfileFactRows: View {
    let facts: HealthProfileFacts?
    var showsMarks: Bool = false

    var body: some View {
        let display = ProfileFactsDisplay(facts: facts)
        VStack(alignment: .leading, spacing: 0) {
            RuledRow(mark: showsMarks ? .person : nil, title: Text("settings.profile.sex"), note: Text("settings.profile.fromHealth")) {
                sexText(display.sex)
            }
            RuledRow(mark: showsMarks ? .calendar : nil, title: Text("settings.profile.birthYear"), note: Text("settings.profile.fromHealth")) {
                birthYearText(display.birthYear)
            }
            if display.showsCycle {
                RuledRow(title: Text("settings.profile.cycle"), note: Text("settings.profile.fromHealth")) {
                    cycleText(display.cycle)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Settings.profileFacts)
    }

    @ViewBuilder
    private func sexText(_ fact: ProfileFactsDisplay.Fact<ProfileFactsDisplay.BiologicalSex>) -> some View {
        switch fact {
        case .notRead: Text("settings.profile.notRead").notebookText(.secondary)
        case .missing: Text("settings.profile.missing").notebookText(.secondary)
        case .value(.female): Text("settings.profile.sex.female").notebookText(.secondary, color: .ink)
        case .value(.male): Text("settings.profile.sex.male").notebookText(.secondary, color: .ink)
        }
    }

    @ViewBuilder
    private func birthYearText(_ fact: ProfileFactsDisplay.Fact<Int>) -> some View {
        switch fact {
        case .notRead: Text("settings.profile.notRead").notebookText(.secondary)
        case .missing: Text("settings.profile.missing").notebookText(.secondary)
        case .value(let year): Text(year, format: .number.grouping(.never)).notebookText(.settingValue)
        }
    }

    @ViewBuilder
    private func cycleText(_ modeling: ProfileFactsDisplay.CycleModeling) -> some View {
        switch modeling {
        case .notRead: Text("settings.profile.notRead").notebookText(.secondary)
        case .notModeled: Text("settings.profile.cycle.notModeled").notebookText(.secondary)
        case .modeled: Text("settings.profile.cycle.modeled").notebookText(.secondary, color: .ink)
        }
    }
}

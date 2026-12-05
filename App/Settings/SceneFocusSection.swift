import AppPresentation
import FocusSession
import SwiftUI
import VitalsCore

/// 设置的「Scene & focus」一节（阶段 6 第 3.4 节；规格 10.2、10.5、9.2；样稿 `p-set`）：四个印出来的小方框——
///
/// - Body age（`bodyAgeOptOut` 取反，R-P7-33）：关掉时各处都不比较年龄；下面一句说明它做了什么。
/// - Hide body age on Home（`hidesAgeLine`，A4：首页没有身体年龄那一条；只在身体年龄开着时有）。两个开关都留（A4、D-UI-10 第 3 条）。
/// - Rate focus sessions（专注结束时自评）。
/// - Personal experiment（裁定 R-P6-21：数据不离开手机、本人的 n = 1 自我实验；开着时一句说明读段与走动段会变一点，关掉时说按节奏表走），
///   下面一个「Learn more ›」推到方法页「个人实验能看出多少」。
///
/// 然后一行「Walk rhythm」▸：今天的画认得出档时（`WalkRhythmToday`）后面一个「Today」小注与那一档的「40 + 5 min」。Footnote: session ratings feed the personal experiment only; the energy forecast learns from check-in energy answers (LP2).
struct SceneFocusSection: View {
    @State private var model: SceneFocusSettingsModel
    @State private var rhythm: RhythmTableModel
    let todayTier: StatusTier?
    let open: (SettingsRoute) -> Void

    init(model: SceneFocusSettingsModel, rhythm: RhythmTableModel, todayTier: StatusTier?, open: @escaping (SettingsRoute) -> Void) {
        _model = State(initialValue: model)
        _rhythm = State(initialValue: rhythm)
        self.todayTier = todayTier
        self.open = open
    }

    var body: some View {
        IndexSection(
            mark: .focus, title: Text("settings.sceneFocus.header"), footnote: Text("settings.sceneFocus.footer"),
            style: .card(seed: SettingsCardSeed.sceneFocus)
        ) {
            // The beta builds' kill switch for the drawn widgets' moving figure, and their stopwatch (how long each took to move
            // after it was added); nothing in the public build.
            DrawnFigure.widgetMotionRow
            DrawnFigure.widgetStopwatchRow
            // The beta builds' clip preview for the drawn widget (any drawn pack the widget's table holds, or the day's);
            // nothing in the public build.
            DrawnFigure.widgetClipRow
            TickBoxRow(title: Text("settings.sceneFocus.bodyAge"), subtitle: Text("settings.sceneFocus.bodyAge.footer"), isOn: $model.showsBodyAge)
                .accessibilityIdentifier(AccessibilityID.Settings.bodyAgeToggle)
            // 身体年龄关掉时首页本来就没有那一条，这一项只在开着时有意义。
            if model.showsBodyAge {
                TickBoxRow(title: Text("settings.sceneFocus.hideAgeLine"), isOn: $model.hidesAgeLine)
                // The beta builds' figure preview (the daily age's phase 2): nothing in the public Release build. Body age off keeps
                // the figure a grown-up (one switch), so the row is there only while body age is on.
                DrawnFigure.settingsRow
            }
            // 节的标识放在总在的那一行（年龄一项会随身体年龄消失）。
            TickBoxRow(title: Text("settings.sceneFocus.selfRating"), isOn: $model.selfRatingEnabled)
                .accessibilityIdentifier(AccessibilityID.Settings.sceneFocus)
            TickBoxRow(title: Text("settings.experiment.title"), subtitle: Text(experimentKey), isOn: $model.experimentEnabled)
                .accessibilityIdentifier(AccessibilityID.Settings.experimentToggle)
            RuledActions {
                Button {
                    open(.methodsTopic(.experimentPower))
                } label: {
                    Text("common.learnMore")
                }
                .buttonStyle(.notebookLink(.regular, showsChevron: true))
            }
            walkRhythmRow
        }
    }

    private var experimentKey: LocalizedStringKey {
        model.experimentEnabled ? "settings.experiment.on" : "settings.experiment.off"
    }

    private var walkRhythmRow: some View {
        RuledRow(
            title: Text("settings.rhythm.title"),
            note: todayTier == nil ? nil : Text("settings.rhythm.today"),
            showsChevron: true,
            action: { open(.rhythm) }
        ) {
            if let todayTier {
                RhythmCycleValue(rhythm: rhythm.rhythm(for: todayTier))
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.rhythmTable)
    }
}

/// 一档的节奏「40 + 5 min」：Reddit Mono 的两个数 + 小号的「min」。读屏读成一句「读 40 分钟，走 5 分钟」。
struct RhythmCycleValue: View {
    let rhythm: Rhythm

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text("settings.rhythm.cycle \(rhythm.readingMinutes) \(rhythm.walkingMinutes)")
                .notebookText(.settingValue)
            Text("settings.rhythm.minUnit")
                .notebookText(.unit)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("settings.rhythm.cycle.spoken \(rhythm.readingMinutes) \(rhythm.walkingMinutes)"))
    }
}

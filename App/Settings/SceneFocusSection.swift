import AppPresentation
import FocusSession
import SwiftUI
import VitalsCore

/// 设置的「Scene & focus」一节（阶段 6 第 3.4 节；规格 10.2、10.5、9.2；样稿 `p-set`）：三个印出来的小方框——
///
/// - Show body age: the one switch over the two stored preferences (D-UI-25, 25 December 2026; `showsBodyAge`). Off, the number
///   and its card are gone. Until then there were two switches, "Body age" and "Hide body age on Home" (A4, D-UI-10 item 3); the
///   sentence under the first went with them, since the name says what the switch does (D-UI-22).
/// - Moving widget, in the builds whose Home Screen widget moves: off, he stands still in it (`DrawnFigure.widgetMotionRow`).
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
            mark: .timer, title: Text("settings.sceneFocus.header"), footnote: Text("settings.sceneFocus.footer"),
            style: .card(seed: SettingsCardSeed.sceneFocus)
        ) {
            TickBoxRow(title: Text("settings.sceneFocus.bodyAge"), isOn: $model.showsBodyAge)
                .accessibilityIdentifier(AccessibilityID.Settings.bodyAgeToggle)
            // The emergency stop of the widget that moves, in the builds that have it (the Beta and the Internal one).
            DrawnFigure.widgetMotionRow
            // A tester's rows, in the Internal build alone (D-UI-25): the drawn widgets' stopwatch (how long each took to move after
            // it was added), the clip the widget plays (any drawn pack its table holds, or the day's), and the figure's age for
            // today, which there is nothing to preview of while the older switch keeps him a grown-up.
            DrawnFigure.widgetStopwatchRow
            DrawnFigure.widgetClipRow
            if !model.keepsFigureGrownUp {
                DrawnFigure.settingsRow
            }
            // The section's identifier is on this row: the rows above it differ with the build.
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

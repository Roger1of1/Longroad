import AppPresentation
import SwiftUI
import VitalsCore

/// 设置 Connections 最上面一行「Night data」（阶段 6 附录 C 裁定 R-P6-35；样稿 `.choice`）：名字、点线引导、两个词 WHOOP / Apple Watch——
/// 生效的那个是墨色、套着铅笔圈（坡度四档里今天那一档的同一个圈），另一个是钢笔蓝（能点的）。点另一个先问（系统确认框：换来源等于换设备——
/// 从下一夜起按新来源、基线重建要几周、之前的数据保留不混用；D-UI-10 第 13 条），确认才写设置（判定在 `NightSourceChoiceModel`）。
/// 组合根随后自己重算来源、记换来源、重建、需要时补申请 Apple 的夜间读项。
///
/// 读屏：一行是一个容器（`settings.nightSource`），两个词各是一个按钮，生效的那个带「已选」。
///
/// 辅助功能字号下与 `RuledRow` 一样上下叠：名字在上、两个词在下，不画点线（不挤扁名字）；两个词并排放不下时（约 AX3 起）再上下叠。
struct NightSourceRow: View {
    @State private var model: NightSourceChoiceModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(model: NightSourceChoiceModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        line
            .padding(.vertical, 1)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.trailingGutter - 6)
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .overlay(alignment: .bottom) {
                NotebookRule()
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Settings.nightSource)
            .confirmationDialog(
                "settings.nightData.confirm.title", isPresented: confirming, titleVisibility: .visible, presenting: model.pendingChoice
            ) { choice in
                // 选择随按钮传回：对话框收起时系统可能先把 isPresented 置假（这里据此 cancel）再跑按钮动作。
                Button(Self.switchKey(choice)) { model.confirm(choice) }
                Button("common.cancel", role: .cancel) { model.cancel() }
            } message: { choice in
                Text(Self.messageKey(choice))
            }
    }

    /// 一行的内容：常规字号名字 · 点线 · 两个词；辅助功能字号上下叠、不画点线。
    @ViewBuilder
    private var line: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                titleText
                stackableChoices
            }
            .padding(.vertical, 10)
        } else {
            HStack(alignment: .center, spacing: 6) {
                titleText
                    .layoutPriority(Self.titleLayoutPriority)
                DottedLeader()
                    .stroke(NotebookColor.ink3.color.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0, 3.5]))
                    .frame(minWidth: 10, maxWidth: .infinity)
                    .frame(height: 1.5)
                    .accessibilityHidden(true)
                choices
                    .layoutPriority(1)
            }
        }
    }

    /// The name's layout priority on the line: below the two choices' 1, above the leader's 0 (`RuledRow`'s rule). At the
    /// leader's rank the two shared what the choices left, and "Night data" wrapped to "Night / data" (Chinese "夜间 / 数据")
    /// beside a leader 86 pt long at the default text size (Mac round of 2 November 2026, `settings_en`, `settings_zh-Hans`).
    private static var titleLayoutPriority: Double { 0.5 }

    /// The row's name; `settings.nightSource.title` for the UI tests' one-line check (`LayoutDefectTests`).
    private var titleText: some View {
        Text("settings.nightData.title")
            .notebookFont(NotebookFont.lead)
            .foregroundStyle(NotebookColor.ink.color)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(AccessibilityID.Settings.nightSourceTitle)
    }

    private var choices: some View {
        HStack(spacing: 2) {
            option(.whoop, Text("settings.nightData.whoop"))
            option(.appleWatch, Text("settings.nightData.appleWatch"))
        }
    }

    /// 最大的几档辅助功能字号：两个词并排放不下时上下叠（不在词中间折行）。One pair of buttons in `RowOrColumnLayout`, not a
    /// `ViewThatFits` with two copies (the audit flags texts in its hidden copy, see `RowOrColumnLayout`).
    private var stackableChoices: some View {
        RowOrColumnLayout(rowSpacing: 2, columnSpacing: 2) {
            option(.whoop, Text("settings.nightData.whoop"))
            option(.appleWatch, Text("settings.nightData.appleWatch"))
        }
    }

    private func option(_ source: NightSource, _ label: Text) -> some View {
        let isChosen: Bool = model.current == source
        return Button {
            model.choose(source)
        } label: {
            label
        }
        .buttonStyle(RingChoiceButtonStyle(isChosen: isChosen))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var confirming: Binding<Bool> {
        Binding {
            model.isConfirming
        } set: { presented in
            if !presented { model.cancel() }
        }
    }

    private static func switchKey(_ source: NightSource) -> LocalizedStringKey {
        switch source {
        case .whoop: "settings.nightData.confirm.switchToWhoop"
        case .appleWatch: "settings.nightData.confirm.switchToAppleWatch"
        }
    }

    private static func messageKey(_ source: NightSource) -> LocalizedStringKey {
        switch source {
        case .whoop: "settings.nightData.confirm.messageWhoop"
        case .appleWatch: "settings.nightData.confirm.messageAppleWatch"
        }
    }
}

/// 两选一的一个词（样稿 `.opt`）：15 中等；选中的墨色、套铅笔圈，没选中的钢笔蓝；至少 44 高，按下垫 `pen-wash`。
///
/// The ring goes around the word and its padding, not around the 44-pt tap area (10 November 2026): around the tap area its ink
/// was 44 pt tall in a 46-pt row and touched the printed rules above and below (`settings_*` of the 9 November Mac round).
/// Around the word it is about 31 pt tall, 7 pt clear of each rule, and hugs the word as the mock's does.
private struct RingChoiceButtonStyle: ButtonStyle {
    let isChosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .notebookFont(NotebookFont.emphasis)
            .foregroundStyle(isChosen ? NotebookColor.ink.color : NotebookColor.pen.color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .pencilCircled(isChosen)
            .frame(minHeight: NotebookMetrics.minimumHitTarget)
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(configuration.isPressed && !isChosen ? NotebookColor.penWash.color : Color.clear)
            }
            .contentShape(.rect)
    }
}

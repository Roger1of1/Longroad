import AppPresentation
import FocusSession
import Insights
import SwiftUI
import VitalsCore

/// 打卡（Field Notebook 第 3 步；样稿 focus-and-feeling p6「Check-in」；D-UI-10 第 14 条）：高弹层（`DetailSheetFrame`，整页）——
/// 页眉「Check-in」+ 此刻，标题「How do you feel right now?」，五个评分小人（A3，与专注自评同一套）选感觉、精力是一条横线上的五个小方框
///（可选），Save；今天记过的那一条（再打开时）；「身体不适」一行勾选框 + 说明。一键感觉打卡（1–5，精力可选 1–5；裁定 R-P7-40）与
/// 「身体不适」的开始 / 好些了 / 删掉（裁定 R-P7-25）的判定都在 `CheckInModel`（有单测），这里只排版。
///
/// - **记下即收起**（第 14 条，`CheckInTests`）：样稿记下后弹层留着、说一句与读数一不一致；这里照旧收起，再打开时「Noted」那一条
///   （`CheckInNotedBlock`）说今天早些时候记的是什么。
/// - 感觉点一个就选中（再点不取消，样稿）；精力点一下打勾、再点擦掉。Save 在选了感觉之前不可用（按钮真的 `.disabled`），旁边一句小字：
///   没选时「Pick how you feel first」，选了说这是哪个时段的打卡（`FeelCheckInRules.slot`，与记下时同一个分法、同一个时区——端口的
///   `CheckInPort.timeZone`，不是系统此刻的时区；按此刻、每分钟刷新——记下时用的是点 Save 的时刻，弹层开着跨过 12 点 / 18 点也不会说错）。
/// - 「身体不适」：勾上 = 从今天起标；标着时再点 = 好些了（结束在今天）；「标错了，删掉」是下面一个小的钢笔链接（第 14 条）。
/// - `exposure`: what Home's picture showed when the sheet opened (LP6 protocol section 3), stored with the check-in.
struct CheckInSheet: View {
    @State private var model: CheckInModel
    /// 打开的时刻：只用于页眉的时刻戳（时段小字按此刻算，见 `saveNote(picked:at:)`）。
    @State private var openedAt = Date()
    /// When the check-in was kept (the success tap is felt then).
    @State private var savedAt: Date?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(port: any CheckInPort, exposure: CheckInExposure?) {
        _model = State(initialValue: CheckInModel(port: port, exposure: exposure))
    }

    /// The sheet's cards (constants per place): how you feel, then feeling unwell.
    private static let feelSeed: Int = 3
    private static let unwellSeed: Int = 8

    var body: some View {
        DetailSheetFrame(
            mark: .checkIn,
            label: Text("scene.checkIn.title"),
            stamp: Text(openedAt, format: .dateTime.hour().minute()),
            close: NotebookCloseAction(identifier: AccessibilityID.CheckIn.close) { dismiss() },
            identifier: AccessibilityID.CheckIn.sheet
        ) {
            sheetContent
        }
        .presentationDetents([.large])
        .choiceFeedback(model.feel)
        .choiceFeedback(model.energy)
        .savedFeedback(savedAt)
        .task { await model.load() }
    }

    /// Two cards on the sheet (D-UI-15 carried to the sheets, 28 October 2026): the question with the figures, the energy boxes,
    /// Save and today's earlier answer; then feeling unwell with its note as fine print.
    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
            NotebookCard(seed: Self.feelSeed, placement: .sheetColumn, top: 16, bottom: 18) {
                DetailPageTitle(Text("scene.checkIn.feel.question"))
                feelStrip
                energySection
                saveRow
                if let latest = model.latestToday {
                    CheckInNotedBlock(checkIn: latest)
                        .padding(.top, 22)
                }
            }
            NotebookCard(seed: Self.unwellSeed, placement: .sheetColumn, top: 16, bottom: 18) {
                unwellSection
            }
        }
    }

    // MARK: - 感觉与精力

    private var feelSelection: SelfRating? {
        model.feel.flatMap { SelfRating(rawValue: $0) }
    }

    /// 五个评分小人（样稿 `rateHTML('feel', …)`：选中的圈上铅笔圈，其余不淡）。
    private var feelStrip: some View {
        RatingFigureStrip(selection: feelSelection) { rating, figure in
            Button {
                model.feel = rating.rawValue
            } label: {
                figure
            }
            .buttonStyle(RatingFigureButtonStyle())
            .accessibilityIdentifier(AccessibilityID.CheckIn.feel + "." + String(rating.rawValue))
        }
        .padding(.horizontal, -4)
    }

    /// 「And your energy?」+ 右边「Optional」，下面五个小方框（样稿 `.sec h3` 与 `.h3n`）。
    ///
    /// `LabelStampLayout` with "Optional" at the line's end, at least 16 pt after the question (the 8 + 8 around the `Spacer` that
    /// first sat between them): same look whenever both fit; when they do not, "Optional" goes under the question. In the
    /// `HStack` the unbreakable "Optional" kept its width and squeezed the question beside it, which the audit flagged in the
    /// pseudo-language pass (Mac close-outs of 22 and 23 October 2026), the pattern the audit lab's `HStack` variant reproduced
    /// (see `LabelStampLayout`).
    private var energySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 16, placement: .lineEnd) {
                Text("scene.checkIn.energy.question")
                    .notebookText(.sectionCaption)
                    .fixedSize(horizontal: false, vertical: true)
                Text("scene.checkIn.optional")
                    .notebookText(.stamp)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 9)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            CheckInEnergyScale(selection: $model.energy)
        }
        .padding(.top, 20)
    }

    // MARK: - 记下

    private var saveLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
    }

    /// Save + 一句小字（样稿 `.save`）；没记下时下面说一句。
    private var saveRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            saveLayout {
                Button {
                    Task {
                        if await model.record() {
                            savedAt = Date()
                            dismiss()
                        }
                    }
                } label: {
                    Text("scene.checkIn.save")
                }
                .buttonStyle(.notebookPrimary)
                .disabled(!model.canRecord)
                .accessibilityIdentifier(AccessibilityID.CheckIn.save)
                let picked = model.feel != nil
                TimelineView(.everyMinute) { context in
                    saveNote(picked: picked, at: context.date)
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if model.failure == .recordFailed {
                Text("scene.checkIn.failure.record")
                    .notebookText(.fine, color: .ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 22)
    }

    /// Save 旁的小字：没选感觉时「Pick how you feel first」；选了按 `date`（`TimelineView(.everyMinute)` 的此刻，整分钟刷新，
    /// 12 点、18 点都在整点上）、按 `model.timeZone` 说时段——与点 Save 时记下的时段一致：同一时刻（`AppEnvironment.recordFeelCheckIn`
    /// 用 `now()`）、同一时区（`CheckInPort.timeZone`，即组合根日历的时区，`FeelCheckInService.record` 用的那个；不是 `TimeZone.current`，
    /// 进程活着时换了时区两者会分开）。
    private func saveNote(picked: Bool, at date: Date) -> Text {
        guard picked else { return Text("scene.checkIn.pickFirst") }
        let offset = TimeInterval(model.timeZone.secondsFromGMT(for: date))
        switch FeelCheckInRules.slot(recordedAt: date, timezoneOffset: offset) {
        case .morning: return Text("scene.checkIn.slot.morning")
        case .afternoon: return Text("scene.checkIn.slot.afternoon")
        case .evening: return Text("scene.checkIn.slot.evening")
        }
    }

    // MARK: - 身体不适

    /// 「Feeling unwell」一节（样稿 `.sec` + `.flag` + `p.small`）：勾选框一行、标着时「标错了，删掉」的钢笔链接、失败一句、说明。
    private var unwellSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("scene.checkIn.unwell.header")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 9)
                .accessibilityAddTraits(.isHeader)
            CheckInUnwellRow(tag: model.unwell, isWorking: model.isWorking) {
                Task { await toggleUnwell() }
            }
            if model.unwell != nil {
                Button {
                    Task { await model.removeUnwellMark() }
                } label: {
                    Text("scene.checkIn.unwell.remove")
                }
                .buttonStyle(.notebookLink())
                .disabled(model.isWorking)
                .padding(.leading, -6)
                .accessibilityIdentifier(AccessibilityID.CheckIn.unwellRemove)
            }
            if model.failure == .tagFailed {
                Text("scene.checkIn.failure.tag")
                    .notebookText(.fine, color: .ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            Text("scene.checkIn.unwell.footer")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }

    /// 没标 → 从今天起标；标着 → 好些了（结束在今天）。
    private func toggleUnwell() async {
        if model.unwell == nil {
            await model.markUnwell()
        } else {
            await model.markBetter()
        }
    }
}

#if DEBUG
/// 预览用的打卡端口：今天早上记过一条「Good」，「身体不适」标着（从今天起）。
@MainActor
private final class PreviewCheckInPort: CheckInPort {
    let timeZone = TimeZone.current
    private let now = Date()
    private var tag: UserStateTag?
    private var latest: FeelCheckIn?

    init(marked: Bool) {
        if marked {
            tag = UserStateTag(id: "state.preview", kind: .feelingUnwell, firstDay: now, lastDay: nil, createdAt: now, source: .userTag)
            latest = FeelCheckIn(
                id: "feel.preview", recordedAt: now.addingTimeInterval(-7_200), timezoneOffset: 0, slot: .morning, feel: 4, energy: 3,
                entry: .app
            )
        }
    }

    func recordFeelCheckIn(feel: Int, energy: Int?, exposure: CheckInExposure?) async throws {}

    func latestCheckInToday() async -> FeelCheckIn? {
        latest
    }

    func activeUnwellTag() async -> UserStateTag? {
        tag
    }

    func beginUnwell() async throws {
        tag = UserStateTag(id: "state.preview", kind: .feelingUnwell, firstDay: now, lastDay: nil, createdAt: now, source: .userTag)
    }

    func endUnwell(id: String) async throws {
        tag = nil
    }

    func removeUnwell(id: String) async throws {
        tag = nil
    }
}

#Preview("Check-in, light") {
    Color.clear.sheet(isPresented: .constant(true)) {
        CheckInSheet(port: PreviewCheckInPort(marked: false), exposure: nil)
    }
}

#Preview("Check-in, marked, dark") {
    Color.clear.sheet(isPresented: .constant(true)) {
        CheckInSheet(port: PreviewCheckInPort(marked: true), exposure: nil)
    }
    .preferredColorScheme(.dark)
}
#endif

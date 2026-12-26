import AppCore
import AppPresentation
import FocusSession
import SceneRendering
import SwiftUI
import VitalsCore

/// 会话结束的弹层（Field Notebook 第 3 步；规格 10.5「自评」）：72% 高的详情页（`DetailSheetFrame`）——页眉是「Focus ended」+ 起止时刻
///（a heading for VoiceOver）。Under it one card: the sentence the session ends with ("You focused for 1h 35m", `SessionEndSummary.sentence`; the Lock
/// Screen's card and the Shortcuts reply say the same one), then the question with five faces（A3，`RatingFigureStrip`）+ Skip；设置里关掉自评时只有 OK。
///
/// - **The numbers are behind the closed row under the card** (25 December 2026, D-UI-28, plan section 4.8), "See the numbers", the pages' own
///   (`NumbersFold`, `SessionNumbers`). Until then they opened the sheet: "Heart rate +6 bpm, Over your usual", "After walks ≤ 5 min". Without a heart rate
///   there is nothing to add to the sentence, and no row (`SessionEndFacts.hasNumbers`). A session of under a minute has no sentence: the card
///   opens with the question.
///
/// - **初始化器不变**（场景屏 `SceneScreenContent` 照旧 `SessionEndSheet(summary:) { rating in … }`）：数字要那一场会话的状态，
///   调用方可以给 `session`（场景屏模型的 `session`，结束后就是这一场）；没给时弹层自己经组合根的 `FocusPort.currentSession()` 取一次
///  （收尾保留期内就是刚结束的那一场），id 对不上就不画数字与时刻戳。
/// - **点一个小人**：那个小人圈上铅笔圈、其余淡到 .38 并不可点，Skip 一行换成「Noted: <词>」，停 0.9 秒（样稿）再交给 `onRate`
///   （场景屏模型据此收起弹层并记下）。弹层在这 0.9 秒里被划掉也照样记——等待被取消时直接交出。
/// - **Skip 与划掉**都经弹层收起的回调（场景屏的 `onDismiss` → `SceneScreenModel.endSheetDismissed()`）记进 `RatingPromptMemory`，
///   保留期内重开 app 不再补弹这一场。没有关闭键（样稿：只有 Skip）。
/// - 字号不设上限：正文在 `DetailSheetFrame` 的滚动区里，中号与整页两档；无障碍字号（或 DEBUG 的 `-DVEndSheetLarge`）只开整页。
///   整张弹层 `privacySensitive`（里面有本人的心率）。
/// - **Height and Home's figure** (D-UI-16): `atFullHeight` tells the screen whether the sheet stands at full height, dragged up
///   or opened there. Under it Home's figure stops walking; above the partial height it walks on (`HomeSheetCover`).
/// - DEBUG 的 `-DVEndSheetSample reading|exercise`：那一句、数字与时刻戳改画样例会话（`DebugLaunchScreen.sampleEndedSession`，
///   截图巡览与审计用）；自评、Skip 与收起照旧走真结束的那一场。
struct SessionEndSheet: View {
    let summary: SessionEndSummary
    let session: FocusSessionState?
    let onRate: (SelfRating) -> Void

    /// 点了小人之后停多久再收起（样稿 0.9 秒）。
    static let notedHold: Duration = .milliseconds(900)

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.copyLanguage) private var language
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?
    /// 调用方没给 `session` 时从组合根取来的那一场。
    @State private var loadedSession: FocusSessionState?
    /// 点了的那个小人（点了之后不能再改）。
    @State private var picked: SelfRating?
    /// The height the person dragged the sheet to; nil until they do.
    @State private var draggedDetent: PresentationDetent?
    /// Set to whether the sheet stands at full height (`HomeSheetCover`).
    @Binding private var atFullHeight: Bool

    init(
        summary: SessionEndSummary, session: FocusSessionState? = nil, atFullHeight: Binding<Bool> = .constant(false),
        onRate: @escaping (SelfRating) -> Void
    ) {
        self.summary = summary
        self.session = session
        _atFullHeight = atFullHeight
        self.onRate = onRate
    }

    /// The sheet's card (a constant per place).
    private static let cardSeed: Int = 6

    var body: some View {
        DetailSheetFrame(
            mark: mark, label: Text("focus.endSheet.ended"), stamp: stamp, labelIsHeading: true, identifier: AccessibilityID.Focus.endSheet
        ) {
            sheetContent
        }
        .privacySensitive()
        // Choosing a figure is also what keeps the note: one tick, as the figure is circled.
        .choiceFeedback(picked)
        .presentationDetents(detents, selection: detentSelection)
        .presentationContentInteraction(.scrolls)
        .onChange(of: shownDetent == .large, initial: true) { _, full in
            atFullHeight = full
        }
        .task { await loadSessionIfNeeded() }
        .task(id: picked) { await commit(picked) }
    }

    // MARK: - 页眉与那一句

    /// The sentence of the session the sheet draws: the ended one's, or the sample's.
    private var sentence: String {
        #if DEBUG
        if DebugLaunchScreen.endSheetSample != nil, let sample = shownSession, let cost = sample.cost {
            return FocusCostCalculator.sentence(session: sample, cost: cost, language: language)
        }
        #endif
        return summary.sentence
    }

    /// 这一场的数字；会话对不上（或还没取到）为 nil。
    private var facts: SessionEndFacts? {
        guard let candidate = shownSession, candidate.id == summary.sessionID else { return nil }
        return SessionEndFacts.make(state: candidate)
    }

    /// 画的那一场：调用方给的或从组合根取来的；DEBUG 的 `-DVEndSheetSample` 换成样例会话（id 用这张弹层的）。Release 里样例恒为 nil。
    private var shownSession: FocusSessionState? {
        #if DEBUG
        if let sample = DebugLaunchScreen.endSheetSample {
            return DebugLaunchScreen.sampleEndedSession(kind: sample, id: summary.sessionID)
        }
        #endif
        return session ?? loadedSession
    }

    private var mark: NotebookMark {
        facts?.kind == .exercise ? .run : .focus
    }

    /// 起止（「10:02 – 11:47 AM」，按 app 的语言与本人的 12 / 24 小时制）。
    private var stamp: Text? {
        guard let facts else { return nil }
        return Text(facts.start..<facts.end, format: .interval.hour().minute())
    }

    /// The partial height shows the whole note, Skip included, over the top of Home's picture. On one card (D-UI-15) the note
    /// is about 40 pt taller than the old half height, which left Skip below the screen (Mac round of 28 October 2026,
    /// `testSessionEndMedium`), so the sheet opens at 72% of the screen instead of `.medium`; a longer note at a larger text size
    /// scrolls inside the sheet (`presentationContentInteraction(.scrolls)`) rather than hiding its end.
    private static let partialDetent: PresentationDetent = .fraction(0.72)

    private var detents: Set<PresentationDetent> {
        dynamicTypeSize.isAccessibilitySize || DebugLaunchScreen.forcesLargeEndSheet ? [.large] : [Self.partialDetent, .large]
    }

    /// The height the sheet stands at, always one it offers: where the person dragged it, else where it opens (the partial
    /// height, or full height where that is the only one).
    private var shownDetent: PresentationDetent {
        if let draggedDetent, detents.contains(draggedDetent) { return draggedDetent }
        return detents.contains(Self.partialDetent) ? Self.partialDetent : .large
    }

    private var detentSelection: Binding<PresentationDetent> {
        Binding {
            shownDetent
        } set: { detent in
            draggedDetent = detent
        }
    }

    // MARK: - 正文

    /// One card (D-UI-15 carried to the sheets, 28 October 2026): the sentence, then the rating with Skip (or OK), so the whole ending reads as one
    /// note. The numbers are the closed row under it, last for VoiceOver too. At the partial height both are in sight on the smallest phone: 64 pt of
    /// header, a card of about 240, a gap of 12 and the row's 50 make 366 of the 480 that are 72% of 667.
    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
            NotebookCard(seed: Self.cardSeed, placement: .sheetColumn, top: 16, bottom: summary.asksForRating ? 8 : 18) {
                if !sentence.isEmpty {
                    Text(verbatim: sentence)
                        .notebookText(.cardHeadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, summary.asksForRating ? 18 : 22)
                }
                if summary.asksForRating {
                    ratingSection
                } else {
                    okButton
                }
            }
            if let facts, facts.hasNumbers {
                NumbersFold {
                    SessionNumbers(items: facts.items)
                }
            }
        }
    }

    /// 问一句、五张脸、Skip（样稿 `.ask`、`.rate`、`.end-foot`）。点过之后 Skip 一行换成「Noted: <词>」。
    private var ratingSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("focus.endSheet.question")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6)
            strip
            if let picked {
                PenCheckNote(notedText(picked))
                    .padding(.top, 10)
            } else {
                footer
            }
        }
    }

    private var strip: some View {
        RatingFigureStrip(selection: picked, isSettled: picked != nil) { rating, figure in
            Button {
                picked = rating
            } label: {
                figure
            }
            .buttonStyle(RatingFigureButtonStyle())
            .disabled(picked != nil)
            .accessibilityIdentifier(AccessibilityID.Focus.ratingFace(rating.rawValue))
        }
        .padding(.horizontal, -4)
    }

    /// 「Noted: Good」：点的那个词钢笔蓝（样稿 `.noted b`）。
    private func notedText(_ rating: SelfRating) -> Text {
        let word = Text(verbatim: SceneVocabulary.selfRatingWord(rating.rawValue, language: language))
            .font(NotebookFont.emphasis)
            .foregroundStyle(NotebookColor.pen.color)
        return Text("focus.endSheet.noted \(word)")
    }

    /// Skip 与一句小字（样稿两端对齐；一行放不下就上下排）。One `LabelStampLayout` (the note at the line's end, at least 20 pt
    /// after Skip, the 10 + 10 around the `Spacer` it replaces) instead of a `ViewThatFits` with two copies of both: one set of
    /// views through the audit's text-size steps (see `RowOrColumnLayout`).
    private var footer: some View {
        LabelStampLayout(alignment: .center, gap: 20, placement: .lineEnd) {
            skipButton
            footnote
        }
        .padding(.top, 10)
    }

    private var skipButton: some View {
        Button {
            dismiss()
        } label: {
            Text("focus.endSheet.skip")
        }
        .buttonStyle(.notebookLink(.regular))
        .padding(.leading, -6)
        .accessibilityIdentifier(AccessibilityID.Focus.skipButton)
    }

    private var footnote: some View {
        Text("focus.endSheet.footnote")
            .notebookText(.fine)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 自评关着：一个 OK（样稿没有这一种；按系统的主按钮画）。
    private var okButton: some View {
        Button {
            dismiss()
        } label: {
            Text("common.ok")
        }
        .buttonStyle(.notebookPrimary)
        .accessibilityIdentifier(AccessibilityID.Focus.okButton)
    }

    // MARK: - 动作

    private func loadSessionIfNeeded() async {
        guard session == nil, loadedSession == nil, let environment else { return }
        loadedSession = try? await environment.currentSession()
    }

    /// 点了小人：停 0.9 秒再交出（被取消——弹层先被划掉——也照样交出，自评不丢）。
    private func commit(_ rating: SelfRating?) async {
        guard let rating else { return }
        try? await Task.sleep(for: Self.notedHold)
        onRate(rating)
    }
}

#if DEBUG
/// 预览：读书（那一句、五张脸、收着的数字）、运动、自评关着（OK）；浅色与深色。
private struct SessionEndSheetPreview: View {
    let kind: FocusKind
    let asksForRating: Bool

    var body: some View {
        Color.clear
            .sheet(isPresented: .constant(true)) {
                SessionEndSheet(summary: summary, session: session) { _ in }
            }
    }

    private var session: FocusSessionState {
        DebugLaunchScreen.sampleEndedSession(kind: kind, id: Self.id)
    }

    private var summary: SessionEndSummary {
        let sentence: String = session.cost.map { FocusCostCalculator.sentence(session: session, cost: $0, language: .en) } ?? ""
        return SessionEndSummary(sessionID: Self.id, sentence: sentence, asksForRating: asksForRating)
    }

    private static let id = UUID(uuidString: "F0C05000-0000-4000-8000-0000000000F1") ?? UUID()
}

#Preview("Focus ended, reading, light") {
    SessionEndSheetPreview(kind: .reading, asksForRating: true)
}

#Preview("Focus ended, reading, dark") {
    SessionEndSheetPreview(kind: .reading, asksForRating: true)
        .preferredColorScheme(.dark)
}

#Preview("Focus ended, exercise") {
    SessionEndSheetPreview(kind: .exercise, asksForRating: true)
}

#Preview("Focus ended, rating off") {
    SessionEndSheetPreview(kind: .reading, asksForRating: false)
}
#endif

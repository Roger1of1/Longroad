import AppCore
import AppPresentation
import Insights
import SceneEngine
import SceneRendering
import SwiftUI

/// What is laid over the scene Home's picture at one moment (`HomeScenePage`): the header (the date, and one mark that opens Details), a
/// notification's landing card, words where there are any, on the ground at the foot the Notebook's grabber with its line and the quick
/// note's mark, and the layer that hears a touch on the picture. All of it in the ink of the time of day (`SceneInk`).
///
/// **The picture stands alone** (D-UI-30, 26 December 2026; `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, 2). On an ordinary
/// day Home says nothing: the day's sentence is what Details begins with (`HomeFrame.dayWords`). Words come only where Home asks for
/// something or answers what was just done, and which those are is one pure function's to say (`SceneHomeWords`); a sample day and the
/// first screen have words of their own (`SceneSampleChrome`). What stands over the picture is decided in `speech` alone. No notes stand on
/// it since 1 December 2026 (Roger: they covered the figure and were a burden; D-UI-23). What explains the day is a touch away: the sky's
/// piece, the road and the person open their pages (`parts`, D-UI-29), and until one of them has been touched a quiet line over the grabber
/// says so (`SceneTouchHint`).
///
/// Nothing is guessed (20 November 2026, outside review A-1): the text column at the top (the date, a landing card, the words and
/// what stands under them) is measured here, a card at the foot by the page (`footHeight`). The column stands on
/// the picture while it ends above the figure; where it would come down onto the figure (a large text size, a long answer on
/// a small screen, a landing card) it scrolls in a view that ends above the figure (`SceneTextColumn`), so no word lies over it
/// (26 November 2026, Roger on his phone). New words are laid out before they are measured, so the column on the picture is also
/// cut off where the figure begins (`AboveTheFigure`): not even for one frame does a word lie on him.
///
/// At the foot the grabber and the quick note's mark stand on the grass in front of the road, their middles on one line, and the line that
/// says what can be tapped over the grabber. A card stands there only while a focus session runs, or on a sample day that asks for
/// something; then the marks give way to it, and what the grass still has room for over it is placed there (`SceneNotebookHandle`). A drag
/// up from anything here but the column's scroll view pulls the Notebook up (`NotebookPull`).
///
/// On a sample day (`sample`, D-UI-25) the stamp stands where the date does. The first screen pulls nothing up: there the line stands
/// alone.
struct SceneHomeOverlay: View {
    let model: SceneScreenModel
    let frame: HomeFrame
    let date: Date
    let size: CGSize
    let insets: EdgeInsets
    /// The nights come from WHOOP: a workout's words name it beside the watch.
    let mentionsWhoop: Bool
    /// The picture's parts that open their pages at a touch now (`HomeScenePage.parts(at:)`).
    let parts: [ScenePart]
    let actions: HomeActions
    /// The cold launch's opening; nil where nothing plays (`HomeScenePage.openingForParts`).
    let opening: HomeOpening?
    let onDataRead: () -> Void
    /// The text column's measured height (the date to the last of the words; without the status bar's inset).
    @Binding var textBlockHeight: CGFloat?
    /// The measured size of the line that says the picture can be touched.
    @Binding var captionSize: CGSize?
    /// The measured height of the card at the foot (`HomeScenePage`); nil until one has been measured. Read only while one stands there.
    let footHeight: CGFloat?
    /// What the page does with a touch, and what it knows of the line that tells of them.
    let touches: SceneTouches
    /// The Notebook pulled up by hand (`NotebookPull`, the page's): on everything here but the column's scroll view, which scrolls.
    let pull: NotebookPull
    /// The sample day's stamp and words; nil on the person's own Home.
    var sample: SceneSampleChrome? = nil

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.notebookMotion) private var motion

    /// Home offers Details here: always on the person's own Home, on a sample day as it asks.
    private var opensDetails: Bool { sample?.showsDetails ?? true }

    /// A card stands at the foot: a running session's, or a sample day's buttons. On every other day the ground runs on to the screen's
    /// lower edge, and the marks stand on it.
    private var hasCard: Bool { sample.map { $0.foot != nil } ?? (sessionPanel != nil) }

    /// Where the picture's ground ends for a finger: at the card's top, else at the screen's lower edge.
    private var groundEnd: CGFloat { size.height - (hasCard ? footHeight ?? 0 : 0) }

    /// How far down the words may come where no figure is in their way: to the card, else to the home indicator.
    private var wordsEnd: CGFloat { hasCard ? groundEnd : size.height - insets.bottom }

    /// The picture hears touches: where a part opens its page, and while a sample's days to try are up.
    private var hearsTouches: Bool {
        !parts.isEmpty || sample?.choices != nil
    }

    /// The words on the page before the paint (`SceneHomeSketch.Plan.onPaper`): the notebook's own inks, in the appearance's
    /// colours (never the time of day's), with no veil (there is no wash under them).
    private static var paperWords: SceneInk.Words {
        SceneInk.Words(
            primary: NotebookColor.ink.color, secondary: NotebookColor.ink2.color, veil: .clear, veilStrength: 0, solid: false
        )
    }

    /// One zone's words: the time of day's over a painted picture, the notebook's on paper.
    private func inkWords(_ ink: SceneInk, _ zone: SceneInkTable.Zone, _ plan: SceneHomeSketch.Plan) -> SceneInk.Words {
        plan.onPaper ? Self.paperWords : ink.words(in: zone)
    }

    /// The pen's marks in the words' column (its links, a sample's rule): the words' ink over a painted picture, nil (the pen's own
    /// colours, by the appearance) on paper (`SceneHomeSketch.Plan.penTakesWordsInk`, D-UI-17).
    private func penInk(_ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> Color? {
        plan.penTakesWordsInk ? ink.primary : nil
    }

    /// The rule's track over a painted picture: the words' ink at `ruleTrackOpacity`; nil (the printed rule) on paper.
    private func ruleTrackInk(_ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> Color? {
        guard plan.penTakesWordsInk else { return nil }
        let opacity: Double = Self.ruleTrackOpacity(increasedContrast: contrast == .increased)
        return ink.primary.opacity(opacity)
    }

    /// How strong the rule's track is in the words' ink over a painted picture: quiet beside its progress (the full ink), by day
    /// and at night (the prototype's `?state=painted&words=fetching`, 24 November 2026); stronger under Increase Contrast.
    static func ruleTrackOpacity(increasedContrast: Bool) -> Double {
        increasedContrast ? 0.34 : 0.22
    }

    /// The text column's inner margins, as drawn (the date and the verdict start 22 pt in; the verdict keeps 28 pt on the right).
    private static let columnLeading: CGFloat = 22
    private static let columnTrailing: CGFloat = 28
    /// The column's air under the status bar.
    private static let columnTop: CGFloat = 2
    /// The air under the column's last line inside its scroll view.
    private static let scrollFoot: CGFloat = 8
    /// The page's own coordinates, those of the picture and of `SceneTouchMap`, for what is touched inside the scroll view.
    private static let picture = "home.picture"
    /// The spot in the notebook the day's words are known by (`changesAsPaper`): the person's own, and a sample day's.
    private var wordsPlace: String { sample == nil ? "home.verdict" : "sample.verdict" }

    var body: some View {
        let parameters: SceneParameters = SceneHomePicture.parameters(model: model, at: date, under: model.chrome)
        let figureBody: SceneFigureBody? = SceneHomePicture.figureBody(
            model: model, parameters: parameters, at: date, isSample: sample != nil
        )
        // The same context as the picture's (`SceneHomePicture`): the bottom inset moves the ground.
        let sceneContext: SceneRenderContext = .appFullScreen(screenBottomInset: insets.bottom)
        let geometry = SceneGeometry(size: size, parameters: parameters, context: sceneContext, figureBody: figureBody)
        let ink = SceneInk(
            daylight: SceneDaylight(at: date, calendar: .autoupdatingCurrent), contrast: contrast, reduceTransparency: reduceTransparency,
            on: HomeCoast.lies(under: parameters)
        )
        let plan: SceneHomeSketch.Plan = SceneHomePicture.plan(model: model, at: date)
        let scrolls: Bool = columnPlacement(geometry) == .scrolls
        let caption: SceneTouchCaption? = caption(ink, plan)
        let placed: SceneNotebookHandle.Placed? = marksPlacement(geometry, plan, hasCaption: caption != nil)
        let map = SceneTouchMap(
            geometry: geometry, grabber: placed?.grabber?.target ?? .zero, note: placed?.note ?? .zero, footTop: groundEnd,
            hasPerson: parts.contains(.you)
        )
        ZStack(alignment: .topLeading) {
            // What a drag up pulls the Notebook from (`NotebookPull`): the picture and the words on it.
            ZStack(alignment: .topLeading) {
                if hearsTouches {
                    SceneTouchLayer(map: map, touched: pictureTouched)
                }
                if !scrolls {
                    column(ink, plan)
                        .padding(.top, insets.top + Self.columnTop)
                        .frame(width: size.width, alignment: .topLeading)
                        .clipShape(AboveTheFigure(limit: SceneTextColumn.figureTop(figureZones: geometry.figureZones)))
                }
            }
            .notebookPull(pull, isOn: opensDetails, open: actions.openNotebook)
            // The scroll view keeps a vertical drag for its scrolling, and hears the taps of the picture it lies over.
            if scrolls {
                scrollingColumn(ink, plan, geometry, map)
            }
            groundMarks(placed, caption: caption, ink, plan)
            #if DEBUG
            if DebugLaunchScreen.marksScene {
                sceneMarks(geometry, map: map, handle: placed?.grabber)
            }
            #endif
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(alignment: .topLeading) { captionMeasure(caption) }
        .coordinateSpace(.named(Self.picture))
        .onChange(of: frame.readouts.isLoaded, initial: true) { _, isLoaded in
            if isLoaded { onDataRead() }
        }
        // On the person's own Home the line has its one day (`SceneTouchHint.shown`): the first one it is drawn on.
        .onChange(of: placed?.caption != nil, initial: true) { _, draws in
            if draws, sample == nil { touches.captionShown(today) }
        }
    }

    // MARK: - The column under the status bar

    /// Where the text column stands (`SceneTextColumn`): on the picture until it is measured and while it ends above the figure;
    /// in a scroll view that ends above the figure where it would come down onto it.
    private func columnPlacement(_ geometry: SceneGeometry) -> SceneTextColumn.Placement {
        guard let textBlockHeight else { return .onPicture }
        let column = SceneTextColumn(
            geometry: geometry, textBottom: insets.top + Self.columnTop + textBlockHeight, stripTop: wordsEnd
        )
        return column.placement
    }

    /// The date, a landing card and the words; its height is measured (`textBlockHeight`) wherever it stands.
    ///
    /// Each has its own ink and its own veil, but where the words are set large or come down low (`SceneInkTable.Zone.sentenceLow`) the date
    /// right over them is one block with them, in their ink, on one veil: beside a second one of the other tone its last line stood at 2.2:1
    /// at dusk. Set large it is in their ink over a landing card too, on its own veil, for it comes down several lines itself.
    private func column(_ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> some View {
        let reach: CGFloat = Self.columnTop + (textBlockHeight ?? 0)
        let isLarge: Bool = dynamicTypeSize > .large
        let zone: SceneInkTable.Zone = SceneInkTable.sentence(on: ink.picture, reach: Double(reach), isLarge: isLarge)
        let said: SceneInk.Words = inkWords(ink, zone, plan)
        let dated: SceneInk.Words = isLarge ? said : inkWords(ink, .skyTop, plan)
        let isOneBlock: Bool = zone == .sentenceLow && model.landing == nil
        return VStack(alignment: .leading, spacing: 8) {
            header(isOneBlock ? said.unveiled : dated)
            if let landing = model.landing {
                landingCard(landing)
            }
            if hasWords {
                words(isOneBlock ? said.unveiled : said, plan)
                    .transition(.opacity)
            }
        }
        .animation(motion == .still ? nil : NotebookMotion.Answer.words.animation, value: homeWords)
        .sceneVeil(isOneBlock ? said : said.unveiled)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            if textBlockHeight != height { textBlockHeight = height }
        }
    }

    /// The column in a scroll view between the status bar and the figure's head (`SceneTextColumn.scrollBottom`), where on the
    /// picture it would come down onto the figure. Before 26 November 2026 the list of notes this grew from ran on down to the
    /// strip, over the figure, on a veil: at a large text size the words covered the figure (Roger, on his phone).
    ///
    /// It lies over the sky, and a scroll view lets no touch through, so what is under it hears the taps beside its words here
    /// (`skyUnderTheWords`): until later on 25 December 2026 the sky could not be asked at these sizes.
    private func scrollingColumn(
        _ ink: SceneInk, _ plan: SceneHomeSketch.Plan, _ geometry: SceneGeometry, _ map: SceneTouchMap
    ) -> some View {
        let bottom: CGFloat = SceneTextColumn.scrollBottom(figureZones: geometry.figureZones, stripTop: wordsEnd)
        let height: CGFloat = max(bottom - insets.top, 0)
        return ScrollView {
            column(ink, plan)
                .padding(.top, Self.columnTop)
                .padding(.bottom, Self.scrollFoot)
                .frame(width: size.width, alignment: .topLeading)
                .frame(minHeight: height, alignment: .top)
                .background { skyUnderTheWords(map) }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: size.width, height: height)
        .padding(.top, insets.top)
        .accessibilityIdentifier(AccessibilityID.Scene.textScroll)
    }

    /// The scroll view's empty part, behind its words: a tap there is a tap on the picture at that place. A tap and not
    /// `SceneTouchLayer`'s finger, which would take the scrolling's.
    @ViewBuilder
    private func skyUnderTheWords(_ map: SceneTouchMap) -> some View {
        if hearsTouches {
            Color.clear
                .contentShape(.rect)
                .onTapGesture(coordinateSpace: .named(Self.picture)) { point in
                    pictureTouched(map.target(at: point))
                }
                .accessibilityHidden(true)
        }
    }

    /// The date, and one mark: Details. Its middle stands over the quick note's (`SceneNotebookHandle.noteMargin`).
    private func header(_ ink: SceneInk.Words) -> some View {
        HStack(spacing: 0) {
            dateOrStamp(ink)
                .padding(.leading, Self.columnLeading)
            Spacer(minLength: 8)
            if opensDetails {
                Button(action: actions.openNotebook) { homeMark(.page) }
                    .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
                    .accessibilityLabel(Text("scene.notebook.button"))
                    .accessibilityIdentifier(AccessibilityID.Scene.notebookButton)
            }
        }
        .padding(.trailing, SceneNotebookHandle.noteMargin)
        .frame(minHeight: NotebookMetrics.minimumHitTarget)
        .sceneVeil(ink)
        // A container of its own, so that its place in VoiceOver's order is the header's as a whole (outside review A-16).
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(40)
    }

    /// Home's two marks are drawn alike: the notebook's pen, as large as the text size asks and never larger than what a finger is given.
    private func homeMark(_ mark: NotebookMark) -> some View {
        let side: CGFloat = min(iconSize, NotebookMetrics.minimumHitTarget)
        return MarkImage(mark)
            .frame(width: side, height: side)
    }

    /// The day the picture is of: today's date, or the sample's stamp, outlined so that it does not read as a date.
    @ViewBuilder
    private func dateOrStamp(_ ink: SceneInk.Words) -> some View {
        if let sample {
            headerLabel(Text(sample.stamp), ink)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .overlay {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(ink.secondary, lineWidth: NotebookMetrics.hairline)
                }
                .accessibilityIdentifier(AccessibilityID.Sample.stamp)
        } else {
            TimelineView(.everyMinute) { context in
                headerLabel(Text(AppClock.shown(context.date), format: .dateTime.weekday(.wide).month(.wide).day()), ink)
            }
        }
    }

    private func headerLabel(_ text: Text, _ ink: SceneInk.Words) -> some View {
        text
            .notebookText(.headerLabel, ink: ink.secondary)
            .textCase(.lowercase)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func landingCard(_ landing: NotificationLanding) -> some View {
        NotificationLandingCard(
            landing: landing,
            onFeedback: { notificationID, useful in
                Task { await model.landingFeedback(useful: useful, for: notificationID) }
            },
            onDismiss: { model.dismissLanding() },
            onCheckIn: actions.checkIn
        )
        // Each notification its own card: an answer given on one is never shown, or sent, as the next one's.
        .id(landing.notificationID)
        .padding(.horizontal, NotebookMetrics.trailingGutter)
        .transition(.opacity)
    }

    /// Something is said over the picture, or stands where words do.
    private var hasWords: Bool {
        sample != nil || homeWords != nil
    }

    /// What is said (`speech`), and what stands under it: a sample's quieter line, its rule while the history is read, and the link of a
    /// sample, of a first focus session or of the trial's last day.
    private func words(_ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let speech {
                SceneSpeechView(speech: speech, ink: ink)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Scene.chromeLine)
                    .accessibilitySortPriority(100)
                    .openingPart(.verdict, of: opening)
            }
            if let line = sample?.line {
                Text(line)
                    .notebookText(.lead, ink: ink.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(AccessibilityID.Sample.line)
                    .accessibilitySortPriority(99)
                    .answersAtOnce(line)
            }
            // "Drawing your own day now": how far the history is read, the column's width, quiet (as the classic Home's).
            if let progress = sample?.progress {
                BackfillRule(fraction: progress, progressInk: penInk(ink, plan), trackInk: ruleTrackInk(ink, plan))
                    .frame(height: 2)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
                    .openingPart(.verdict, of: opening)
            }
            if let link = sample?.link {
                penLink(Text(link.title), ink, plan, open: link.open)
                    .accessibilityIdentifier(link.identifier)
                    .accessibilitySortPriority(98)
            }
            if homeWords == .session, frame.offersWalkReminder {
                penLink(Text("focus.remindMe"), ink, plan, open: actions.remindOfWalks)
                    .accessibilityIdentifier(AccessibilityID.Focus.remindMe)
                    .accessibilitySortPriority(98)
            }
            // One small line, and not a headline: it is said on a day whose picture stands alone.
            if homeWords == .trialEnding {
                penLink(Text("scene.trialEndingSoon"), ink, plan, open: actions.openTrialPaywall)
                    .accessibilityHint(Text("scene.trialEndingSoon.hint"))
                    .accessibilityIdentifier(AccessibilityID.Scene.trialEndingSoon)
                    .accessibilitySortPriority(98)
                    .openingPart(.verdict, of: opening)
            }
        }
        .padding(.leading, Self.columnLeading)
        .padding(.trailing, Self.columnTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sceneVeil(ink)
    }

    // MARK: - What is said

    /// What the person's own Home says now (`SceneHomeWords`); nil on an ordinary day, and on a sample day, which has words of its own.
    private var homeWords: SceneHomeWords? {
        guard sample == nil else { return nil }
        return SceneHomeWords.resolve(chrome: model.chrome, isInSession: sessionPanel != nil)
    }

    /// The largest words over the picture at this moment, and whose they are: the one place that decides it. A sample day's own headline, or
    /// its day's sentence; on the person's own Home what a session, a notice or a setup says. Nil on every other day.
    private var speech: SceneSpeech? {
        if let sample {
            return sample.headline.map { Self.sampleSpeech($0, spokenValue: spokenProgress) } ?? sampleDaySpeech
        }
        switch homeWords {
        case .session?: return sessionSpeech
        case .notice?: return systemSpeech
        case .setup?:
            var speech: SceneSpeech? = systemSpeech
            speech?.touch = actions.openSetup
            speech?.spokenHint = Text("scene.setup.hint")
            speech?.identifier = AccessibilityID.Scene.setupPrompt
            return speech
        case .trialEnding?, nil: return nil
        }
    }

    /// The running session, where the person's own Home tells of it.
    private var sessionPanel: FocusPanelState? {
        sample == nil && frame.layout.showsSessionEntry ? frame.panel : nil
    }

    /// The running session's words. They come and go as a day's sentence does.
    private var sessionSpeech: SceneSpeech? {
        guard let panel = sessionPanel else { return nil }
        let words: SceneSessionWords? = SceneSessionWords.make(
            stage: HomeFrame.stage(of: panel), end: panel.progress.interval.upperBound, nextWalkMinutes: panel.nextWalkMinutes,
            returnsToFocus: panel.returnsToFocus, mentionsWhoop: mentionsWhoop, at: frame.readouts.now, calendar: .autoupdatingCurrent
        )
        return words.map { words in
            let next: String? = words.next?.words(locale)
            return SceneSpeech(
                voice: .day(place: wordsPlace), headline: words.headline.words(locale), quieter: next,
                identifier: AccessibilityID.Focus.headline, spokenValue: next.map { Text(verbatim: $0) }
            )
        }
    }

    /// What the system has to say: a notice, or what only the person can do.
    private var systemSpeech: SceneSpeech? {
        model.chrome.sentence(firstPictureDay: nil).map { SceneSpeech(voice: .day(place: wordsPlace), headline: $0) }
    }

    /// How far the history is read, in VoiceOver's three words and never a number, as on the classic Home.
    private var spokenProgress: Text? {
        sample?.progress.map { Text(QualitativeProgressValue.key(for: ProgressBucket.bucket(fraction: $0))) }
    }

    /// A sample's own headline; a button where it asks for something ("Add your birthday"), as Home's own setup prompt is.
    private static func sampleSpeech(_ headline: SceneSampleChrome.Headline, spokenValue: Text?) -> SceneSpeech {
        SceneSpeech(
            voice: .sample(headline.text), headline: headline.text, touch: headline.open, identifier: headline.identifier ?? "",
            spokenValue: spokenValue, spokenHint: headline.open == nil ? nil : Text("scene.setup.hint")
        )
    }

    /// The sample day in its own sentence, which the person's own Home keeps for Details.
    private var sampleDaySpeech: SceneSpeech? {
        frame.dayWords(locale, calendar: .autoupdatingCurrent).map { words in
            SceneSpeech(voice: .day(place: wordsPlace), headline: words, identifier: AccessibilityID.Scene.dayVerdict, isPrivate: true)
        }
    }

    private var today: LocalDay {
        LocalDay(date: date, calendar: .autoupdatingCurrent)
    }

    /// A pen link with its chevron, its words on the column's edge.
    private func penLink(
        _ words: Text, _ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan, open: @escaping () -> Void
    ) -> some View {
        Button(action: open) {
            LabelStampLayout(alignment: .center, gap: 2) {
                words
                    .fixedSize(horizontal: false, vertical: true)
                LinkChevron()
            }
        }
        .buttonStyle(.notebookLink(.regular, ink: penInk(ink, plan)))
        .padding(.leading, -6)
    }

    // MARK: - Touches on the picture

    /// A touch on the picture opens the page of the part it landed on. The open sky, a part without a page here and the headline do
    /// nothing; the grabber takes its own touches (`SceneNotebookHandleView`). While a sample's days to try are up, a touch on him draws the
    /// next one and nothing opens.
    private func pictureTouched(_ target: SceneTouchMap.Target?) {
        if let choices = sample?.choices {
            if target == .part(.you), let next = choices.next { choices.choose(next) }
            return
        }
        guard case .part(let part)? = target, parts.contains(part) else { return }
        touches.open(part)
    }

    // MARK: - The marks on the ground

    /// Something can be pulled up here: the grabber stands.
    private func hasGrabber(_ plan: SceneHomeSketch.Plan) -> Bool {
        plan.showsMarks && opensDetails
    }

    /// The quick note is a touch away: wherever the person can check in, and no card stands at the foot.
    private func hasNote(_ plan: SceneHomeSketch.Plan) -> Bool {
        plan.showsMarks && frame.layout.showsCheckIn && !hasCard
    }

    /// The line that says the picture can be touched, where it is asked for: on the days `SceneTouchHint` gives it, and not while a focus
    /// session's words and card are what Home is about. Whether it fits is `marksPlacement`'s.
    private func caption(_ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> SceneTouchCaption? {
        guard sessionPanel == nil else { return nil }
        let line: CatalogLine? = touches.hint.caption(parts: parts, on: today, isSample: sample != nil, voiceOver: voiceOver)
        return line.map { line in
            SceneTouchCaption(words: line.words(locale), standsAlone: hasCard, ink: inkWords(ink, .ground, plan))
        }
    }

    /// Where the grabber, its line and the quick note's mark stand (`SceneNotebookHandle`): on the grass in front of the road, never on the
    /// road or on him. Nil until a card that stands there, and a line that is asked for, are measured, so that nothing moves when they are.
    /// Where the grass has no room for the line it is left out; the header's mark and the swipe remain in every state.
    private func marksPlacement(
        _ geometry: SceneGeometry, _ plan: SceneHomeSketch.Plan, hasCaption: Bool
    ) -> SceneNotebookHandle.Placed? {
        guard captionSize != nil || !hasCaption, footHeight != nil || !hasCard else { return nil }
        let foot: SceneNotebookHandle.Foot = hasCard ? .card(top: groundEnd) : .open(bottomInset: insets.bottom)
        return SceneNotebookHandle.place(
            geometry: geometry, foot: foot, hasGrabber: hasGrabber(plan), hasNote: hasNote(plan), caption: hasCaption ? captionSize : nil
        )
    }

    /// The marks in the ground zone's ink; they arrive with the foot in the opening. Where a card comes or goes they are others, and the two
    /// cross over in place: nothing slides.
    private func groundMarks(
        _ placed: SceneNotebookHandle.Placed?, caption: SceneTouchCaption?, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan
    ) -> some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                if let caption, let line = placed?.caption {
                    captionView(caption, at: line)
                }
                // The handle takes its own taps and pulls (`SceneNotebookHandleView`).
                if let grabber = placed?.grabber {
                    handleView(grabber, ink, plan)
                }
                if let note = placed?.note {
                    noteView(at: note, ink, plan)
                }
            }
            .id(hasCard)
            .transition(.opacity)
        }
        .animation(motion == .still ? nil : NotebookMotion.Answer.words.animation, value: hasCard)
    }

    /// The line on the ground. A finger on its words means the ground they lie on.
    private func captionView(_ caption: SceneTouchCaption, at line: CGRect) -> some View {
        caption
            .accessibilityIdentifier(AccessibilityID.Scene.touchCaption)
            .position(x: line.midX, y: line.midY)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .allowsHitTesting(false)
            .openingPart(.sceneStrip, of: opening)
    }

    /// The quick note's mark: "How do you feel?" in one touch.
    private func noteView(at note: CGRect, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> some View {
        Button(action: actions.checkIn) { homeMark(.checkIn) }
            .buttonStyle(SceneIconButtonStyle(ink: inkWords(ink, .ground, plan).primary))
            .accessibilityLabel(Text("scene.link.checkIn"))
            .accessibilityIdentifier(AccessibilityID.Scene.checkInLink)
            .position(x: note.midX, y: note.midY)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .accessibilitySortPriority(10)
            .openingPart(.sceneStrip, of: opening)
    }

    /// The line drawn unseen for its size, wherever it will stand and whether it fits or not.
    @ViewBuilder
    private func captionMeasure(_ caption: SceneTouchCaption?) -> some View {
        if let caption {
            caption
                .onGeometryChange(for: CGSize.self) { proxy in
                    proxy.size
                } action: { newSize in
                    if captionSize != newSize { captionSize = newSize }
                }
                .hidden()
                .accessibilityHidden(true)
        }
    }

    /// The handle opens the Notebook as the header's mark does.
    private func handleView(
        _ grabber: SceneNotebookHandle.Grabber, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan
    ) -> some View {
        SceneNotebookHandleView(placed: grabber, ink: inkWords(ink, .ground, plan).primary, pull: pull, open: actions.openNotebook)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .openingPart(.sceneStrip, of: opening)
    }

    #if DEBUG
    /// DEBUG's marks for the UI tests (`DebugLaunchScreen.marksScene`): one invisible element per zone where the figure's frames
    /// reach (`SceneGeometry.figureZones`), which the tests hold the words off; and one for each thing on the picture that does something
    /// at a touch now, none of which has an element of its own a test could find: the sky's piece, the figure, a place on the hill beside
    /// him, on the road, and the Notebook's grabber. Nothing to see and nothing to touch: a tap on a mark lands on what it marks.
    private func sceneMarks(_ geometry: SceneGeometry, map: SceneTouchMap, handle: SceneNotebookHandle.Grabber?) -> some View {
        let zones: [CGRect] = geometry.figureZones
        let isLeft: Bool = geometry.figureGround.x < size.width / 2
        let hillX: CGFloat = size.width * (isLeft ? 0.9 : 0.1)
        let hill = CGRect(x: hillX - 10, y: geometry.groundY(at: hillX) + 12, width: 20, height: 20)
        return ZStack(alignment: .topLeading) {
            ForEach(zones.indices, id: \.self) { index in
                mark(on: zones[index], label: "figure reach \(index)", identifier: AccessibilityID.Scene.figureReach(index))
            }
            if let sky = map.sky, parts.contains(.sky) {
                mark(on: sky, label: "sky", identifier: AccessibilityID.Scene.skyPiece)
            }
            if parts.contains(.you) || sample?.choices != nil {
                mark(on: geometry.figureRect, label: "figure", identifier: AccessibilityID.Scene.figure)
            }
            if parts.contains(.hill) {
                mark(on: hill, label: "hill", identifier: AccessibilityID.Scene.hill)
            }
            if let handle {
                mark(on: handle.target, label: "notebook handle", identifier: AccessibilityID.Scene.handleMark)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func mark(on rect: CGRect, label: String, identifier: String) -> some View {
        Color.clear
            .frame(width: max(rect.width, 1), height: max(rect.height, 1))
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityIdentifier(identifier)
            .position(x: rect.midX, y: rect.midY)
    }
    #endif
}

/// What the scene Home's page does with a touch on its picture (`HomeScenePage`), and what it knows of the line that tells of them.
struct SceneTouches {
    /// Whether the line that says the picture can be touched still stands.
    let hint: SceneTouchHint
    /// Opens the page of the part that was touched.
    let open: (ScenePart) -> Void
    /// The line stands on the person's own Home on this day.
    let captionShown: (LocalDay) -> Void
}

/// Cuts the column on the picture off where the figure begins (`limit`, in the view's own points; nil: no figure), and only where it
/// would come down that far: a column that ends above him keeps the wash round its words whole. New words are laid out one step
/// before their height moves the column into its scroll view.
private struct AboveTheFigure: Shape {
    let limit: CGFloat?

    /// How far the words' wash and a card's shadow reach over the column's edges.
    private nonisolated static let overhang: CGFloat = 40

    func path(in rect: CGRect) -> Path {
        let whole: CGRect = rect.insetBy(dx: -Self.overhang, dy: -Self.overhang)
        guard let limit, rect.maxY > limit + 0.01 else { return Path(whole) }
        return Path(CGRect(x: whole.minX, y: whole.minY, width: whole.width, height: max(limit - whole.minY, 0)))
    }
}

extension View {
    /// Words that change under a finger, as the sample days' do in "How it works": when `content` changes, the new ones are there in a
    /// plain 0.12 s fade in place (`NotebookMotion.Answer.words`), with no fold and no slide (`changesAsPaper` is for words that change by
    /// themselves). The same fade under Reduce Motion; at once in the still mode.
    func answersAtOnce<Content: Equatable>(_ content: Content) -> some View {
        modifier(AnswerWords(content: content))
    }
}

private struct AnswerWords<Words: Equatable>: ViewModifier {
    let content: Words

    @Environment(\.notebookMotion) private var motion

    init(content: Words) {
        self.content = content
    }

    func body(content view: Content) -> some View {
        // New words are a new view, so the two cross over; told apart by their description, because a catalogue key cannot be hashed.
        ZStack(alignment: .topLeading) {
            view
                .id(MotionFingerprint.of(String(describing: content)))
                .transition(.opacity)
        }
        .animation(motion == .still ? nil : NotebookMotion.Answer.words.animation, value: content)
    }
}

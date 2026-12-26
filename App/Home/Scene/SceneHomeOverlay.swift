import AppCore
import AppPresentation
import Insights
import SceneEngine
import SceneRendering
import SwiftUI

/// What is laid over the scene Home's picture at one moment (`HomeScenePage`): the header (the date, the Details button and the
/// settings button), a notification's landing card, the words, the Notebook's grabber with its line, and the layer that hears a touch on
/// the picture. All of it in the ink of the time of day (`SceneInk`). Since 1 December 2026 no notes stand on the picture: Roger,
/// "人上面有那个 energy you today recovery 那些东西，完全就是就是一个累赘，完全就是遮住的，一点用都没有。那一块要整个去掉，就整个 app
/// 给它做的干净一点" (the Energy, You today, Recovery and Day so far notes over the figure were a burden and covered it; D-UI-23).
///
/// **The words are one sentence, and nothing stands under it** (D-UI-29, 25 December 2026; `docs/plans/2026-12-25-coast-and-pages.md`, 8.1).
/// A day without a sentence of its own is told by the person in the picture, or by the sky or the hill where nothing is known of them
/// (`SceneAnswer.speaker`; D-UI-25). While a focus session runs its own words stand where the day's do (`SceneSessionWords`). What is
/// said, and by whom, is decided in `speech` alone. What explains the day is a touch away: the sky's piece, the road and the person open
/// their pages (`parts`), and until one of them has been touched a quiet line under the grabber says so (`SceneTouchHint`).
///
/// Nothing is guessed (20 November 2026, outside review A-1): the text column at the top (the date, a landing card, the words and
/// what stands under them) is measured here, the strip at the foot by the page (`footHeight`). The column stands on
/// the picture while it ends above the figure; where it would come down onto the figure (a large text size, a long answer on
/// a small screen, a landing card) it scrolls in a view that ends above the figure (`SceneTextColumn`), so no word lies over it
/// (26 November 2026, Roger on his phone). New words are laid out before they are measured, so the column on the picture is also
/// cut off where the figure begins (`AboveTheFigure`): not even for one frame does a word lie on him.
///
/// The Notebook's grabber and the line under it (21 November 2026, `SceneNotebookHandle`) stand in the band between the ground line's low
/// end (or the figure's lowest reach, where that is lower) and the foot's measured top; the line, and then the grabber, are left out
/// where they do not fit. A drag up from anything here but the column's scroll view pulls the Notebook up (`NotebookPull`).
///
/// On a sample day (`sample`, D-UI-25) the stamp stands where the date does, and the sample's words where the day's do. The first screen
/// pulls nothing up: there the line stands alone.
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
    /// The measured height of what stands at the foot (`HomeScenePage`).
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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    /// Home offers Details here, and Settings: always on the person's own Home, on a sample day as it asks.
    private var opensDetails: Bool { sample?.showsDetails ?? true }
    private var opensSettings: Bool { sample?.showsSettings ?? true }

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
    /// and at night (the prototype's `?state=painted&words=fetching`, 24 November 2026); stronger under Increase Contrast, as the
    /// Notebook handle's grabber is (`SceneNotebookHandleView.gripOpacity`).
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
        let placed: SceneNotebookHandle.Placed? = handlePlacement(geometry, plan, hasCaption: caption != nil)
        let map = SceneTouchMap(
            geometry: geometry, grabber: placed?.grabber?.target ?? .zero, footTop: size.height - (footHeight ?? 0),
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
            if let caption, let line = placed?.caption {
                captionView(caption, at: line)
            }
            // The handle takes its own taps and pulls (`SceneNotebookHandleView`).
            if let grabber = placed?.grabber {
                handleView(grabber, ink, plan)
            }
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
            geometry: geometry, textBottom: insets.top + Self.columnTop + textBlockHeight, stripTop: size.height - (footHeight ?? 0)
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
            words(isOneBlock ? said.unveiled : said, plan)
        }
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
        let stripTop: CGFloat = size.height - (footHeight ?? 0)
        let bottom: CGFloat = SceneTextColumn.scrollBottom(figureZones: geometry.figureZones, stripTop: stripTop)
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

    private func header(_ ink: SceneInk.Words) -> some View {
        HStack(spacing: 0) {
            dateOrStamp(ink)
                .padding(.leading, Self.columnLeading)
            Spacer(minLength: 8)
            if opensDetails {
                Button(action: actions.openNotebook) { detailsLabel }
                    .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
                    .accessibilityLabel(Text("scene.notebook.button"))
                    .accessibilityIdentifier(AccessibilityID.Scene.notebookButton)
            }
            if opensSettings {
                Button(action: actions.openSettings) {
                    MarkImage(.settings)
                        .frame(width: iconSize, height: iconSize)
                }
                .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
                .accessibilityLabel(Text("common.settings"))
                .accessibilityIdentifier(AccessibilityID.Scene.settingsButton)
            }
        }
        .padding(.trailing, 6)
        .frame(minHeight: NotebookMetrics.minimumHitTarget)
        .sceneVeil(ink)
        // A container of its own, so that its place in VoiceOver's order is the header's as a whole (outside review A-16).
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(40)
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

    /// The button that opens Details says its name: nobody guessed the page icon (D-UI-25). At the accessibility text sizes, where
    /// the word would leave the date no room, the icon stands for it.
    @ViewBuilder
    private var detailsLabel: some View {
        if dynamicTypeSize.isAccessibilitySize {
            MarkImage(.page)
                .frame(width: iconSize, height: iconSize)
        } else {
            Text("scene.notebook.button")
                .notebookFont(NotebookFont.button)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
        }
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

    /// What is said (`speech`), and what stands under it: a sample's quieter line, its rule while the history is read, and the link of a
    /// sample or of a first focus session.
    private func words(_ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> some View {
        let isSession: Bool = sessionWords(plan) != nil
        return VStack(alignment: .leading, spacing: 8) {
            if let speech = speech(plan) {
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
            if isSession, frame.offersWalkReminder {
                penLink(Text("focus.remindMe"), ink, plan, open: actions.remindOfWalks)
                    .accessibilityIdentifier(AccessibilityID.Focus.remindMe)
                    .accessibilitySortPriority(98)
            }
        }
        .padding(.leading, Self.columnLeading)
        .padding(.trailing, Self.columnTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sceneVeil(ink)
    }

    // MARK: - What is said

    /// The words at the top at this moment, and whose they are: the one place that decides it. A sample day's own headline, else a
    /// running focus session's, else the day's, or on a day without a sentence what one of the parts says; nil: none (the entitlement is
    /// pending, or there is nothing to say).
    private func speech(_ plan: SceneHomeSketch.Plan) -> SceneSpeech? {
        if let headline = sample?.headline { return Self.sampleSpeech(headline, spokenValue: spokenProgress) }
        guard plan.showsWords else { return nil }
        if let words = sessionWords(plan) { return sessionSpeech(words) }
        if let speaker { return speakerSpeech(speaker) }
        return daySpeech
    }

    /// The running session, where Home tells of it in the day's place.
    private var sessionPanel: FocusPanelState? {
        sample == nil && frame.layout.showsSessionEntry ? frame.panel : nil
    }

    /// The running session's words where they are what is said: not over what Home has to say at once (a session that could not be ended).
    private func sessionWords(_ plan: SceneHomeSketch.Plan) -> SceneSessionWords? {
        guard plan.showsWords, let panel = sessionPanel else { return nil }
        if case .notice? = frame.verdict?.state { return nil }
        return SceneSessionWords.make(
            stage: HomeFrame.stage(of: panel), end: panel.progress.interval.upperBound, nextWalkMinutes: panel.nextWalkMinutes,
            returnsToFocus: panel.returnsToFocus, mentionsWhoop: mentionsWhoop, at: frame.readouts.now, calendar: .autoupdatingCurrent
        )
    }

    /// A session's words are Home's own: they come and go as the day's sentence does.
    private func sessionSpeech(_ words: SceneSessionWords) -> SceneSpeech {
        let next: String? = words.next?.words(locale)
        return SceneSpeech(
            voice: .day(place: wordsPlace), headline: words.headline.words(locale), quieter: next,
            identifier: AccessibilityID.Focus.headline, spokenValue: next.map { Text(verbatim: $0) }
        )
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

    /// The part that speaks for a day without a sentence of its own; nil on every other day, while a session's words stand there, and
    /// while nothing is known yet.
    private var speaker: ScenePart? {
        guard frame.verdict == nil, sessionPanel == nil else { return nil }
        return SceneAnswer.speaker(among: parts, person: frame.readouts.figureAge, sky: frame.readouts.weather)
    }

    /// Its sentence as the day's headline. The fact behind it is on the part's page.
    private func speakerSpeech(_ part: ScenePart) -> SceneSpeech {
        let answer: SceneAnswer = frame.answer(part, calendar: .autoupdatingCurrent)
        return SceneSpeech(
            voice: .day(place: wordsPlace), headline: answer.sentence.words(locale), identifier: AccessibilityID.Scene.dayVerdict,
            isPrivate: true
        )
    }

    /// The day's: its sentence of advice, or what the system has to say. The links the classic Home's line holds are here too.
    ///
    /// A settled day's own sentence carries `AccessibilityID.Scene.dayVerdict` (the container keeps `chromeLine` in every state); an
    /// unsettled picture's sentence, which a first run without a ready night source can show, carries none.
    private var daySpeech: SceneSpeech? {
        guard let verdict = frame.verdict, let sentence = verdict.state.sentence(firstPictureDay: verdict.firstPictureDay) else { return nil }
        var speech = SceneSpeech(voice: .day(place: wordsPlace), headline: sentence)
        switch verdict.state {
        case .setup:
            speech.touch = actions.openSetup
            speech.spokenHint = Text("scene.setup.hint")
            speech.identifier = AccessibilityID.Scene.setupPrompt
        case .trialEndingSoon:
            speech.touch = actions.openTrialPaywall
            speech.spokenHint = Text("scene.trialEndingSoon.hint")
            speech.identifier = AccessibilityID.Scene.trialEndingSoon
        case .subtitle:
            speech.isPrivate = true
            speech.identifier = model.hasSettledSnapshot ? AccessibilityID.Scene.dayVerdict : ""
        case .firstRun:
            // Said by the sample day that stands in this page's place until the first picture (`SampleStatus`), and not here while the
            // one page gives way to the other.
            return nil
        case .notice, .pendingEntitlement, .locked, .empty:
            break
        }
        return speech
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

    // MARK: - The Notebook's handle and the line under it

    /// Something can be pulled up here: the grabber stands.
    private func hasGrabber(_ plan: SceneHomeSketch.Plan) -> Bool {
        plan.showsHandle && opensDetails
    }

    /// The line that says the picture can be touched, where it is asked for: on the days `SceneTouchHint` gives it, and not while a focus
    /// session's words and row are what Home is about. Whether it fits is `handlePlacement`'s.
    private func caption(_ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> SceneTouchCaption? {
        guard sessionPanel == nil else { return nil }
        let line: CatalogLine? = touches.hint.caption(parts: parts, on: today, isSample: sample != nil, voiceOver: voiceOver)
        return line.map { line in
            SceneTouchCaption(words: line.words(locale), standsAlone: !hasGrabber(plan), ink: inkWords(ink, .ground, plan))
        }
    }

    /// Where the grabber and the line stand: in the band from the ground line's low end (or the figure's lowest reach, where that is lower)
    /// to the foot's measured top. Nil until the foot, and a line that is asked for, are measured, so that nothing moves when they are.
    /// Never over the figure: where the strip comes up over the ground (the largest text sizes) there is no band and nothing stands in it;
    /// the header's button and the swipe remain.
    private func handlePlacement(
        _ geometry: SceneGeometry, _ plan: SceneHomeSketch.Plan, hasCaption: Bool
    ) -> SceneNotebookHandle.Placed? {
        guard let footHeight, captionSize != nil || !hasCaption else { return nil }
        return SceneNotebookHandle.place(
            geometry: geometry, footTop: size.height - footHeight, hasGrabber: hasGrabber(plan), caption: hasCaption ? captionSize : nil
        )
    }

    /// The line on the ground. A finger on its words means the road they lie on; it arrives with the strip in the opening, as the grabber does.
    private func captionView(_ caption: SceneTouchCaption, at line: CGRect) -> some View {
        caption
            .accessibilityIdentifier(AccessibilityID.Scene.touchCaption)
            .position(x: line.midX, y: line.midY)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .allowsHitTesting(false)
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

    /// The handle in the ground zone's ink; it arrives with the strip in the opening and opens the Notebook as the header's button does.
    private func handleView(
        _ grabber: SceneNotebookHandle.Grabber, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan
    ) -> some View {
        let groundWords: SceneInk.Words = inkWords(ink, .ground, plan)
        let chalk: Bool = plan.onPaper ? colorScheme == .dark : ink.isChalk(in: .ground)
        return SceneNotebookHandleView(
            placed: grabber, words: groundWords, chalk: chalk, increasedContrast: ink.increasedContrast, pull: pull,
            open: actions.openNotebook
        )
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .openingPart(.sceneStrip, of: opening)
    }

    #if DEBUG
    /// DEBUG's marks for the UI tests (`DebugLaunchScreen.marksScene`): one invisible element per zone where the figure's frames
    /// reach (`SceneGeometry.figureZones`), which the tests hold the words off; and one for each thing on the picture that does something
    /// at a touch now, none of which has an element of its own a test could find: the sky's piece, the figure, a place on the hill beside
    /// him, and the Notebook's grabber. Nothing to see and nothing to touch: a tap on a mark lands on what it marks.
    private func sceneMarks(_ geometry: SceneGeometry, map: SceneTouchMap, handle: SceneNotebookHandle.Grabber?) -> some View {
        let zones: [CGRect] = geometry.figureZones
        let isLeft: Bool = geometry.figureGround.x < size.width / 2
        let hill = CGRect(x: size.width * (isLeft ? 0.9 : 0.1) - 10, y: map.footTop - 30, width: 20, height: 20)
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

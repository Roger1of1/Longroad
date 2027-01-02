import Foundation
import SceneEngine
import SceneRendering
import Storage
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// The Hillside Walker on the Home Screen, in every build since 28 December 2026 (D-UI-34; until then the Internal and Beta builds'
/// alone; the Lock Screen's sizes are `SceneWidget`): **a picture without a word in which he lives** (26 December 2026, D-UI-31;
/// docs/plans/2026-12-26-picture-alone-and-living-widget.md).
///
/// He walks along the scene Home's coast on the day's hill, under the day's sky (`SceneDrawnLightView`, `DrawnFigureCoast`), as large as the
/// picture lets him be (`SceneComposition.living`), and the road goes back under his steps. **It is one long film** (1 January 2027, D-UI-35;
/// docs/plans/2027-01-01-widget-film.md; docs/handoffs/widget-film-engine.md): always the same twenty lanes, in entries that change only where
/// nothing moves (Roger, Beta 2932.2: it stalled and cut where entries and clips changed, and the road stood still). He is out walking at every
/// hour he is up, on a tired day and before his first day's data too, sits by the road in the evening, and sleeps at night. A finger on him is
/// answered (`DrawnFigureTouch`), one beside him opens the app. Not one of it is a claim the day does not make (`DrawnFilmMood`).
///
/// What moves are texts: timers in fonts whose glyphs are pictures (`DrawnFilmLanes`). The timeline goes on where the one before it was and never
/// waits for the app (`DrawnFilmTimelineProvider`). Where he may not move he stands still in the same picture (`DrawnFigureMotion`); where he
/// cannot be drawn the painted scene stands in.
///
/// Its kind keeps the word "prototype", a stored name: a widget already on a Home Screen stays where it is.
struct DrawnFigureWidget: Widget {
    static let kind = "com.longroad.app.widget.drawn-prototype"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: DrawnFilmTimelineProvider(kind: Self.kind)) { entry in
            DrawnFilmEntryView(entry: entry)
                .unredactedSample(entry.scene.isSample)
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        .configurationDisplayName(WidgetCopy.displayName.text(WidgetLanguage.current))
        .description(Self.about.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }

    /// The gallery's sentence: he lives there, unless this build's never moves.
    private static var about: LocalizedCopy {
        DrawnFigureMotionSwitch.buildIsStill ? WidgetFacts.stillGalleryDescription : WidgetFacts.galleryDescription
    }
}

/// One entry: the picture round him, and what he does in it from its date on.
struct DrawnFigureEntry: TimelineEntry {
    let scene: SceneEntry
    /// The minute he plays over and over; nil: his clips cannot be read, and the painted scene stands in.
    let minute: DrawnFigureMinute?
    /// Him looking at us, wherever in the minute a finger finds him in a stay (`DrawnFigureTouch`); nil: he does not in this one.
    var looks: DrawnFigureLooks?
    /// He stands still in the picture due at this tenth of the minute: the placeholder, the gallery, a snapshot. nil: he moves, as in every entry
    /// of a timeline.
    var holds: Int?
    /// Which touch in a row its timeline answers (the tester's line says it); nil: none.
    var answers: Int?
    /// What a tester has picked in the Internal build's Settings; always nil in every other build.
    var pick: DrawnFigureTesterPick?
    /// Where it stands in its timeline; nil: a placeholder or a snapshot.
    var place: DrawnFigureReceipts.Place?

    var date: Date { scene.date }
    var relevance: TimelineEntryRelevance? { scene.relevance }
}

/// The entry drawn: the scene with him in it, and the place where a finger finds him.
struct DrawnFigureEntryView: View {
    let entry: DrawnFigureEntry
    /// Whose entry it is: the touch test's touches are its own.
    var kind: String = DrawnFigureWidget.kind

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsWidgetContainerBackground) private var showsContainerBackground
    @Environment(\.redactionReasons) private var redactionReasons
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let environment: DrawnFigureMotion.Environment = .reading(
            renderingMode: renderingMode, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
        let picture = DrawnFigurePicture(entry: entry, environment: environment)
        let widget = DrawnFigureWidgetName(kind: kind, family: family)
        // WidgetKit draws this entry now, in this process.
        let still: String? = if let picture { picture.still?.inWords } else { "not drawn" }
        let _: Void = DrawnFigureReceipts.drew(entry.place, still: still, of: widget)
        #if LONGROAD_MOTION_TEST
        let tester: String? = DrawnFigureDiagnostic(picture: picture, environment: environment, entry: entry).line(WidgetLanguage.current)
        // This entry drawn, once, and what it showed.
        let _: Void = DrawnFigureStopwatchLog.rendered(picture, of: widget, entry: entry)
        #else
        let tester: String? = nil
        #endif
        ZStack(alignment: .topLeading) {
            if let picture {
                scene(picture)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: label(tester)))
                if picture.answersTouches, entry.scene.content.placeholder == nil, !entry.scene.isSample {
                    GeometryReader { proxy in
                        touch(picture, size: proxy.size)
                    }
                }
            } else if entry.minute != nil {
                // His pictures cannot be drawn (a font that is not registered): the painted scene, as wordless.
                SceneEntryView(entry: entry.scene)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: label(tester)))
            } else {
                // No table at all: the painted widget, with its own words and buttons.
                SceneEntryView(entry: entry.scene)
            }
        }
    }

    private var canvas: SceneCanvas { family == .systemMedium ? .systemMedium : .systemSmall }
    private var isOneInk: Bool { renderingMode != .fullColor }
    private var daylight: SceneDaylight { SceneDaylight(at: entry.date, calendar: .autoupdatingCurrent) }

    /// The scene in two layers, he in the accent's: a tinted or clear Home Screen paints each in an ink of its own.
    private func scene(_ picture: DrawnFigurePicture) -> some View {
        ZStack(alignment: .topLeading) {
            backdrop(picture)
            figure(picture.motion)
        }
    }

    /// Everything behind him, his pool of shadow too.
    private func backdrop(_ picture: DrawnFigurePicture) -> some View {
        let parameters: SceneParameters = entry.scene.content.parameters
        let coast: SceneCoast? = entry.pick?.leavesOut(.coast) == true ? nil : DrawnFigureCoast.coast
        return SceneDrawnLightView(parameters: parameters, context: context(.backdrop), motion: picture.motion)
            .environment(\.sceneFigureBody, WidgetStoreAccess.figureBody(level: picture.minute.age))
            .environment(\.sceneCoast, coast)
    }

    /// He alone: as the minute has him, or looking at us.
    private func figure(_ motion: SceneDrawnFigure.Motion) -> some View {
        SceneDrawnLightView(parameters: entry.scene.content.parameters, context: context(.figure), motion: motion)
            .widgetAccentable()
    }

    private func context(_ layers: SceneLayers) -> SceneRenderContext {
        .widget(canvas, monochrome: isOneInk, layers: layers, daylight: daylight, composition: .living)
    }

    @ViewBuilder
    private func touch(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        let place = SceneTouchPlace(
            parameters: entry.scene.content.parameters, canvas: canvas, size: size, body: picture.outline, tall: picture.tall
        )
        if let place {
            DrawnFigureTouch(
                place: place, size: size, daylight: daylight, isOneInk: isOneInk, hasStrokes: entry.pick?.leavesOut(.strokes) != true,
                widget: DrawnFigureWidgetName(kind: kind, family: family)
            ) {
                // Not `look(picture, size: size)`: with it in the control a finger goes through to the app (29 December 2026,
                // `DrawnFigureTouch`). He turns to us with the new timeline.
                EmptyView()
            }
        }
    }

    /// Him looking at us over his place in the picture, in the same two inks: for the moment of a touch, once there is a way to show it that
    /// leaves the control its finger (docs/handoffs/living-widget.md, "The touch").
    @ViewBuilder
    private func look(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        if let looking = picture.looking, let room = picture.roomLookedFrom {
            let frame: CGRect = SceneTouchPlace.frame(
                of: room, tall: picture.tall, parameters: entry.scene.content.parameters, canvas: canvas, size: size,
                displayScale: Double(displayScale)
            )
            DrawnFigureLooksView(
                covers: looking.looks.covers, frame: frame, size: size, reference: DrawnFigureMinute.reference(for: entry.date)
            ) {
                backdrop(picture)
            } figure: {
                figure(looking.motion)
            }
        }
    }

    /// What VoiceOver says over the picture: the day's sentence and the whole picture by its names (`SceneWidgetEntry.spoken`), in the
    /// Internal build with the tester's line after it, which is drawn nowhere. Where the system hides private content, the scene's words
    /// alone (the outside review's W-14).
    private func label(_ tester: String?) -> String {
        let content: SceneWidgetEntry = entry.scene.content
        let scene: String = SceneVocabulary.accessibilityLabel(for: content.parameters, language: WidgetLanguage.current)
        guard !redactionReasons.contains(.privacy) else { return scene }
        let spoken: String = content.spoken ?? scene
        guard let tester else { return spoken }
        return spoken + ". " + tester
    }
}

/// The emergency stop (20 November 2026, the outside review's W-4): Settings' "Moving widget" turned off, or a build whose widget never
/// moves. He then stands still in his place, and a widget that misbehaves on one phone can be stopped without a new build.
///
/// `LONGROAD_STILL_WIDGET` is the condition Release and Beta are both built with if the moving widget may not go out
/// (docs/handoffs/widget-animation.md).
enum DrawnFigureMotionSwitch {
    /// The App Group key (the app writes the same one).
    static let key = "LongroadDrawnFigureStill"

    /// The build's own switch: its widget never moves.
    static var buildIsStill: Bool {
        #if LONGROAD_STILL_WIDGET
        true
        #else
        false
        #endif
    }

    /// Whether the moving figure is turned off.
    static var isOff: Bool {
        buildIsStill || (UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)?.bool(forKey: key) ?? false)
    }
}

extension DrawnFigureMotion.Environment {
    /// What the widget's view reads, with Low Power Mode as the process sees it when the entry is drawn, and the emergency stop.
    static func reading(
        renderingMode: WidgetRenderingMode, luminanceReduced: Bool, reduceMotion: Bool, showsContainerBackground: Bool
    ) -> DrawnFigureMotion.Environment {
        let rendering: Rendering
        if renderingMode == .fullColor {
            rendering = .fullColor
        } else if renderingMode == .accented {
            rendering = .accented
        } else {
            rendering = .vibrant
        }
        return DrawnFigureMotion.Environment(
            rendering: rendering, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            switchedOff: DrawnFigureMotionSwitch.isOff
        )
    }
}

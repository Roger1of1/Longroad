import Foundation
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// One entry of the widget's timeline: a place in the film of his day, and the picture round him.
struct DrawnFilmTimelineEntry: TimelineEntry {
    /// The day's own picture under it: what the Smart Stack is told of the entry, whether it is the gallery's sample, and what is painted where he
    /// cannot be drawn.
    let scene: SceneEntry
    /// nil: the film cannot be read, and the painted widget stands in, with its own words.
    let film: DrawnFilmEntry?
    /// How much its timeline gives the system: in a lighter one the ground stands still under him.
    var weight: DrawnFigureWeight = .whole
    /// He stands still in it: the placeholder, the gallery, a snapshot. Never an entry of a timeline.
    var isHeld = false
    /// Which touch in a row its timeline answers (the tester's line says it); nil: none.
    var answers: Int?
    /// What a tester has picked in the Internal build's Settings; always nil in every other build.
    var pick: DrawnFilmPick?
    /// Where it stands in its timeline; nil: a placeholder or a snapshot.
    var place: DrawnFigureReceipts.Place?

    var date: Date { scene.date }
    var relevance: TimelineEntryRelevance? { scene.relevance }
}

/// The entry drawn: the scene with him in it, and the place where a finger finds him.
struct DrawnFilmEntryView: View {
    let entry: DrawnFilmTimelineEntry
    /// Whose entry it is: the touch test's touches are its own.
    var kind: String = DrawnFigureWidget.kind

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsWidgetContainerBackground) private var showsContainerBackground
    @Environment(\.redactionReasons) private var redactionReasons

    var body: some View {
        let environment: DrawnFigureMotion.Environment = .reading(
            renderingMode: renderingMode, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
        let picture = DrawnFilmPicture(entry, environment: environment)
        // WidgetKit draws this entry now, in this process.
        let still: String? = if let picture { picture.still?.inWords } else { "not drawn" }
        let _: Void = DrawnFigureReceipts.drew(entry.place, still: still, of: widget)
        #if LONGROAD_MOTION_TEST
        let diagnostic = DrawnFilmDiagnostic(picture: picture, environment: environment, entry: entry)
        let tester: String? = diagnostic.line(WidgetLanguage.current)
        // This entry drawn, once, and what it showed.
        let _: Void = DrawnFigureStopwatchLog.rendered(
            diagnostic.shown, of: widget, entry: entry.date, startsStill: entry.isHeld, clip: entry.pick?.rawValue
        )
        #else
        let tester: String? = nil
        #endif
        if let picture, let film = entry.film {
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    scene(picture, film, size: proxy.size)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: label(film, picture.parameters(canvas: canvas, size: proxy.size), tester: tester)))
                    if picture.answersTouches, film.look.scene.placeholder == nil, !entry.scene.isSample {
                        touch(picture, film, size: proxy.size)
                    }
                }
            }
        } else if let film = entry.film {
            // His pictures cannot be drawn (a font that is not registered): the painted scene, as wordless.
            SceneEntryView(entry: entry.scene)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: label(film, entry.scene.content.parameters, tester: tester)))
        } else {
            // No film at all: the painted widget, with its own words and buttons.
            SceneEntryView(entry: entry.scene)
        }
    }

    private var widget: DrawnFigureWidgetName { DrawnFigureWidgetName(kind: kind, family: family) }
    private var canvas: SceneCanvas { family == .systemMedium ? .systemMedium : .systemSmall }
    private var isOneInk: Bool { renderingMode != .fullColor }

    @ViewBuilder
    private func scene(_ picture: DrawnFilmPicture, _ film: DrawnFilmEntry, size: CGSize) -> some View {
        #if LONGROAD_MOTION_TEST
        // What is left of the pictures where the letters that hold them have no colour of their own (`DrawnFilmPick.Layer.ink`). The shutters' squares
        // keep their white. Or no picture, but texts whose changes are counted (`TextRates`).
        if entry.pick == .rates {
            TextRates(date: entry.date, size: size)
        } else if entry.pick?.leavesOut(.ink) == true {
            layers(picture, film, size: size)
                .foregroundStyle(.clear)
        } else {
            layers(picture, film, size: size)
        }
        #else
        layers(picture, film, size: size)
        #endif
    }

    /// The scene in two layers, he in the accent's: a tinted or clear Home Screen paints each in an ink of its own. Everything that stands behind him is
    /// in the first, the ground under him and his pool of shadow too.
    private func layers(_ picture: DrawnFilmPicture, _ film: DrawnFilmEntry, size: CGSize) -> some View {
        let parameters: SceneParameters = picture.parameters(canvas: canvas, size: size)
        let coast: SceneCoast? = entry.pick?.leavesOut(.coast) == true ? nil : DrawnFigureCoast.coast
        return ZStack(alignment: .topLeading) {
            SceneDrawnLightView(parameters: parameters, context: context(.backdrop, film), people: picture.people, ground: picture.ground)
                .environment(\.sceneFigureBody, WidgetStoreAccess.figureBody(level: film.age))
                .environment(\.sceneCoast, coast)
            SceneDrawnLightView(parameters: parameters, context: context(.figure, film), people: picture.people, ground: nil)
                .widgetAccentable()
        }
    }

    private func context(_ layers: SceneLayers, _ film: DrawnFilmEntry) -> SceneRenderContext {
        .widget(canvas, monochrome: isOneInk, layers: layers, daylight: film.look.scene.light, composition: .living)
    }

    @ViewBuilder
    private func touch(_ picture: DrawnFilmPicture, _ film: DrawnFilmEntry, size: CGSize) -> some View {
        let parameters: SceneParameters = picture.parameters(canvas: canvas, size: size)
        if let place = SceneTouchPlace(parameters: parameters, canvas: canvas, size: size, body: picture.outline, tall: picture.tall) {
            DrawnFigureTouch(
                place: place, daylight: film.look.scene.light, isOneInk: isOneInk, hasStrokes: entry.pick?.leavesOut(.strokes) != true, widget: widget
            )
        }
    }

    /// What VoiceOver says over the picture: the day's sentence and the whole picture by its names (`DrawnFilmLook.spoken`), in the Internal build with
    /// the tester's line after it, which is drawn nowhere. Where the system hides what is private, what can be seen (the outside review's W-14).
    private func label(_ film: DrawnFilmEntry, _ parameters: SceneParameters, tester: String?) -> String {
        guard !redactionReasons.contains(.privacy) else {
            return SceneVocabulary.livingLabel(for: parameters, language: WidgetLanguage.current)
        }
        return [film.look.spoken, tester].compactMap { $0 }.joined(separator: ". ")
    }
}

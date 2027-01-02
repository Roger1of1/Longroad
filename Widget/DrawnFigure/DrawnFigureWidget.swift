import Foundation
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

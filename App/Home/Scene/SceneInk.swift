import AppPresentation
import SceneRendering
import SwiftUI

/// The ink the scene Home's words are set in, over the picture (product v3, 13 November 2026). The words lie on the painting, not on
/// the paper, so their ink follows the time of day the painting is lit at (D-UI-17, `SceneDaylight`), not the appearance: the day's
/// ink by day and at dusk, chalk at night; the words on the ground a warmer pair, as the pencil of the hill's line is. Which zone of
/// words turns when, and the soft veil that holds the contrast while it does, are `SceneInkTable`'s, checked against the washes
/// themselves by `tools/watercolor-art/check_scene_ink.py` (4.5:1 at the 5th percentile in every sky, evening and morning).
struct SceneInk: Equatable {
    /// The night's share of the moment the picture is lit at (`SceneDaylight.night`).
    let night: Double

    init(daylight: SceneDaylight) {
        night = daylight.night
    }

    /// One zone's words: the ink of names and values, the quieter ink of notes, and the veil behind them.
    struct Words: Equatable {
        let primary: Color
        let secondary: Color
        /// The veil's tone and strength (0 to 1): a soft wash of the opposite tone behind the words, never a box.
        let veil: Color
        let veilStrength: Double
    }

    func words(in zone: SceneInkTable.Zone) -> Words {
        let chalk: Bool = SceneInkTable.usesChalk(zone, night: night)
        let onGround: Bool = zone == .ground
        let hexes: (primary: UInt32, secondary: UInt32)
        switch (onGround, chalk) {
        case (false, false): hexes = (0x262C38, 0x38404F)
        case (false, true): hexes = (0xF0EADF, 0xE2DCCE)
        case (true, false): hexes = (0x2B2620, 0x3A3228)
        case (true, true): hexes = (0xF2EAD8, 0xE4DAC4)
        }
        return Words(
            primary: Self.color(hexes.primary), secondary: Self.color(hexes.secondary), veil: Self.color(chalk ? 0x1B1F30 : 0xF2EBDA),
            veilStrength: SceneInkTable.veilStrength(zone, night: night)
        )
    }

    private static func color(_ hex: UInt32) -> Color {
        let red: Double = Double((hex >> 16) & 0xFF) / 255
        let green: Double = Double((hex >> 8) & 0xFF) / 255
        let blue: Double = Double(hex & 0xFF) / 255
        return Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }
}

extension View {
    /// The soft wash behind a zone's words: a rounded shape of the veil's tone, blurred into the painting, so the words keep their
    /// contrast while the wash under them is neither light enough for the ink nor dark enough for chalk. Nothing when it has no
    /// strength; never a box (the blur is wider than the corner).
    func sceneVeil(_ words: SceneInk.Words) -> some View {
        background {
            if words.veilStrength > 0.005 {
                RoundedRectangle(cornerRadius: 20)
                    .fill(words.veil.opacity(words.veilStrength))
                    .padding(-10)
                    .blur(radius: 12)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// The scene Home's icon buttons (the notebook, Settings): 44 x 44, the picture's ink, a faint wash under a press.
struct SceneIconButtonStyle: ButtonStyle {
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(ink)
            .frame(minWidth: NotebookMetrics.minimumHitTarget, minHeight: NotebookMetrics.minimumHitTarget)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(configuration.isPressed ? ink.opacity(0.12) : Color.clear)
            }
            .contentShape(.rect)
    }
}

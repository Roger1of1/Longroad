import AppPresentation
import SceneRendering
import SwiftUI

/// The ink the scene Home's words are set in, over the picture (product v3, 13 November 2026). The words lie on the painting, not on
/// the paper, so their ink follows the time of day the painting is lit at (D-UI-17, `SceneDaylight`), not the appearance: the day's
/// ink by day and at dusk, chalk at night; the words on the ground a warmer pair, as the pencil of the hill's line is. Which zone of
/// words turns when, and the soft veil that holds the contrast while it does, are `SceneInkTable`'s, checked against the washes
/// themselves by `tools/watercolor-art/check_scene_ink.py` (4.5:1 at the 5th percentile in every sky, evening and morning).
///
/// The person's own settings come first (20 November 2026, outside review A-5): under Increase Contrast every word takes one deeper
/// ink (or one brighter chalk) and the veil is never weaker than `increasedContrastVeil`; under Reduce Transparency the veil is a
/// solid, unblurred wash.
struct SceneInk: Equatable {
    /// The night's share of the moment the picture is lit at (`SceneDaylight.night`).
    let night: Double
    /// Increase Contrast is on.
    let increasedContrast: Bool
    /// Reduce Transparency is on.
    let solidVeil: Bool

    init(daylight: SceneDaylight, contrast: ColorSchemeContrast = .standard, reduceTransparency: Bool = false) {
        night = daylight.night
        increasedContrast = contrast == .increased
        solidVeil = reduceTransparency
    }

    /// One zone's words: the ink of names and values, the quieter ink of notes, and the veil behind them.
    struct Words: Equatable {
        let primary: Color
        let secondary: Color
        /// The veil's tone and strength (0 to 1): a soft wash of the opposite tone behind the words, never a box.
        let veil: Color
        let veilStrength: Double
        /// Reduce Transparency: the veil is drawn solid and unblurred, whatever its strength.
        let solid: Bool

        /// The words with a veil at least `strength` strong (the notes as a list, which run over every zone of the picture).
        func veiled(atLeast strength: Double) -> Words {
            Words(primary: primary, secondary: secondary, veil: veil, veilStrength: max(veilStrength, strength), solid: solid)
        }
    }

    /// The veil's least strength under Increase Contrast.
    static let increasedContrastVeil: Double = 0.45

    func words(in zone: SceneInkTable.Zone) -> Words {
        let chalk: Bool = SceneInkTable.usesChalk(zone, night: night)
        let hexes: (primary: UInt32, secondary: UInt32) = Self.hexes(onGround: zone == .ground, chalk: chalk, increased: increasedContrast)
        let strength: Double = SceneInkTable.veilStrength(zone, night: night)
        return Words(
            primary: Self.color(hexes.primary), secondary: Self.color(hexes.secondary), veil: Self.color(chalk ? 0x1B1F30 : 0xF2EBDA),
            veilStrength: increasedContrast ? max(strength, Self.increasedContrastVeil) : strength, solid: solidVeil
        )
    }

    /// The pair of inks: the sky's and the ground's (warmer), the day's ink and the night's chalk; under Increase Contrast one ink
    /// deeper than either day ink, or one chalk brighter than either chalk, for names and values alike.
    private static func hexes(onGround: Bool, chalk: Bool, increased: Bool) -> (primary: UInt32, secondary: UInt32) {
        switch (onGround, chalk, increased) {
        case (_, false, true): (0x14171F, 0x14171F)
        case (_, true, true): (0xFFFBF2, 0xFFFBF2)
        case (false, false, false): (0x262C38, 0x38404F)
        case (false, true, false): (0xF0EADF, 0xE2DCCE)
        case (true, false, false): (0x2B2620, 0x3A3228)
        case (true, true, false): (0xF2EAD8, 0xE4DAC4)
        }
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
    /// strength; never a box (the blur is wider than the corner). Under Reduce Transparency a solid wash, unblurred, always there.
    func sceneVeil(_ words: SceneInk.Words) -> some View {
        background {
            if words.solid {
                RoundedRectangle(cornerRadius: 12)
                    .fill(words.veil.opacity(SceneVeil.solidOpacity))
                    .padding(-6)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            } else if words.veilStrength > 0.005 {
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

/// The veil's constants.
enum SceneVeil {
    /// The solid wash's opacity under Reduce Transparency: the painting shows faintly through, the words read as on paper.
    static let solidOpacity: Double = 0.92
    /// The least strength of the veil behind the notes as a list (`SceneHomeOverlay`): the list runs over sky, figure and ground.
    static let listStrength: Double = 0.7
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

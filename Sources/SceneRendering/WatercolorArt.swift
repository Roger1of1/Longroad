import CoreGraphics
import FigureRig
import Foundation
import ImageIO

/// The watercolor renderer's art (UI decision D-UI-13, 24 October 2026: the picture follows the illustrator's painting).
///
/// The figure is the illustrator's own: her PSD cut at the joints into 20 parts (the parts lab on `claude/character-parts-lab`),
/// placed each frame by a pose source (`FigurePoseSource`) and drawn by `WatercolorFigure`. Its images
/// (`Resources/figure-part-<part>.png`) and their table (`FigurePartArt`) are written by
/// `tools/watercolor-art/build_figure_parts.py`. The sky and the hill are painted procedurally until she paints them, by
/// `tools/watercolor-art/build_scene_art.py`, and the sun, the moon, the clouds and the rain by
/// `tools/watercolor-art/build_sky_pieces.py`: wet paint without a line, as the coast behind them (D-UI-32, 26 December 2026)
/// (`Resources/watercolor-*.png`). The app, the widget and `swift test` read the same files through `Bundle.module`.
enum WatercolorArt {

    /// The figure's drawing box around its ground point (figure space, PSD pixels): 0.8 of its drawn height to either side, 1.3
    /// above and 0.25 below, room for the longest stride, arm swing and lean a pose source gives. The figure's canvas ends here.
    static let figureCanvas: RigRect = {
        let height: Double = FigurePartArt.figureHeight
        return RigRect(x: -0.8 * height, y: -1.3 * height, width: 1.6 * height, height: 1.55 * height)
    }()

    /// The figure's ground shadow (`watercolor-shadow`, cut from the hill's wash by tools/watercolor-art/build_scene_art.py):
    /// its sheet (px) and the row of the ground line in it; the pool hangs under that row.
    enum Shadow {
        static let sheet = CGSize(width: 384, height: 96)
        static let line: CGFloat = 8

        /// The hill wash's mean colour (`watercolor-hill`, the night's `watercolor-hill-dark`; the files' sRGB pixels averaged,
        /// within a level): what the widget's light picture multiplies the pool's pigment by beforehand, since it lays the pool
        /// plainly, with no blend (`SceneDrawnLightView`, 7 December 2026). The painted scene multiplies it over the hill itself.
        static func hillTint(dark: Bool) -> SceneColor {
            SceneColor(hex: dark ? 0x5C4B34 : 0xD3B384)
        }

        /// The pool on the coast's path (`WatercolorPathShadow`): its brown, and how dark it is from its middle to its ends (a share of
        /// its half length) at full strength. The sample's, which the owner chose the coast from (`docs/specs/ui-mocks/coast/scene.js`).
        static let path = SceneColor(hex: 0x482E1C)
        static let pathStops: [(location: CGFloat, opacity: Double)] = [(0, 0.42), (0.55, 0.26), (1, 0)]
    }

    /// The pencil that outlines the hill (points): the warm near-black of the figure's contours; chalky on the dark page.
    static func pencil(dark: Bool) -> SceneColor {
        dark ? SceneColor(hex: 0xE2D6C4) : SceneColor(hex: 0x3A2C26)
    }
    static let pencilWidth: CGFloat = 1.6
    static let pencilOpacity: Double = 0.9
    /// A rainy day's hill, a little heavier (spec 10.1, "坡面颜色略沉"): the palette's shade over the hill's wash.
    static let rainHillShade: Double = 0.2

    /// The book a reading figure holds (PSD pixels: ochre boards, paper pages), in the far hand, which the PSD draws swung
    /// forward. Since 14 November 2026 (Roger: the figure is a puppet; before, a shallow V seen edge-on, 88 x 60 PSD px, on the phone
    /// a 6 px white tick) the book a reader holds in side view: the back of the near cover as a quadrilateral about the face's
    /// size (`bookSize`, times the body's height over the reference's), its lower edge `bookReach.y` of its height below the grip,
    /// which is the point `bookGrip` (shares of the far hand's drawn box: the reference's hand is 101 x 109 PSD px, the grip at 50,
    /// 55) of the far hand's part space, and `bookReach.x` of its width from its left edge (the five-piece figure held its lower
    /// right there), turned about the grip so that its lower edge lies at `bookTilt` degrees on the page (the top towards the eyes, whichever way the hand is turned); the page block is a light sliver
    /// `bookPages` PSD pixels wide along its upper and far edges. The book follows the hand's strip. Its pencil outline is `bookOutline` PSD
    /// pixels, never under `bookOutlineMinimum` points. The Python mirror is tools/watercolor-art/render_figure_action.py BOOK.
    static let bookSize = CGSize(width: 150, height: 110)
    static let bookGrip = CGPoint(x: 50.0 / 101, y: 55.0 / 109)
    static let bookReach = CGPoint(x: 0.55, y: 0.05)
    static let bookTilt: Double = -30
    static let bookPages: CGFloat = 11
    static let bookOutline: CGFloat = 2.4
    static let bookOutlineMinimum: CGFloat = 0.45
    /// The outline is a pencil line as soft as the parts' own (14 November 2026: the book's was heavier and blacker).
    static let bookOutlineOpacity: Double = 0.8

    /// One piece of scene art (main actor: views draw on it). `dark` picks the `-dark` file where one exists.
    @MainActor
    static func image(_ name: String, dark: Bool = false) -> CGImage? {
        let light: String = "watercolor-" + name
        guard dark else { return cachedImage(resource: light) }
        return cachedImage(resource: light + "-dark") ?? cachedImage(resource: light)
    }

    /// One part of the figure.
    @MainActor
    static func image(_ part: FigurePart) -> CGImage? {
        cachedImage(resource: figurePartResource(part))
    }

    /// An attachment's image (`FigurePartArt.attachmentKeys`, `<part>@<attachment>`), or nil: the part's own image is drawn
    /// then, so attachments are not among `allResourceNames`.
    @MainActor
    static func image(attachment key: String) -> CGImage? {
        cachedImage(resource: figurePartResource(attachment: key))
    }

    /// Whether every piece of art is in the package's resources (files only, nothing decoded): the registry falls back to
    /// the placeholder renderer when one is missing.
    static var isAvailable: Bool {
        allResourceNames.allSatisfy { url(for: $0) != nil }
    }

    /// Every piece of scene art the renderer draws (light files; the dark ones are optional). The sun shows only by day (D-UI-17), so
    /// it has one file; so does the figure's ground shadow, which is multiplied over either hill. The moon's dark file is the night
    /// sky's; its light one stands on a light card only (`SceneSkyStill`).
    static let sceneArtNames: [String] = [
        "sky-clear", "sky-cloudy", "sky-rain", "hill", "sun", "moon", "cloud", "raincloud", "rain", "shadow",
    ]

    /// Every resource the renderer needs: the scene's light art and the figure's parts.
    static let allResourceNames: [String] = sceneArtNames.map { "watercolor-" + $0 }
        + FigurePart.allCases.map { WatercolorArt.figurePartResource($0) }

    static func figurePartResource(_ part: FigurePart) -> String {
        "figure-part-" + part.rawValue
    }

    /// `figure-part-<part>@<attachment>`, written by tools/watercolor-art/build_figure_parts.py.
    static func figurePartResource(attachment key: String) -> String {
        "figure-part-" + key
    }

    /// Kept in an `NSCache`, which lets go under memory pressure: the app screen redraws the figure every frame while it walks
    /// (a cached `CGImage` keeps its decoded pixels after the first draw, so a frame decodes nothing), and a widget runs under a
    /// memory limit of about 30 MB.
    @MainActor private static let cache = NSCache<NSString, CGImage>()

    @MainActor
    private static func cachedImage(resource name: String) -> CGImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }
        guard let loaded = load(name) else { return nil }
        cache.setObject(loaded, forKey: name as NSString)
        return loaded
    }

    /// The package's file of that name, or nil (the tests ask which art has a dark one).
    static func url(for name: String) -> URL? {
        Bundle.module.url(forResource: name, withExtension: "png")
    }

    private static func load(_ name: String) -> CGImage? {
        guard let url = url(for: name), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

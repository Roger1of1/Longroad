import CoreGraphics
import FigureRig
import Foundation
import ImageIO

/// The watercolor renderer's art (UI decision D-UI-13, 24 October 2026: the picture follows the illustrator's painting).
///
/// The figure is the illustrator's own: her PSD cut at the joints into 20 parts (the parts lab on `claude/character-parts-lab`),
/// placed each frame by a pose source (`FigurePoseSource`) and drawn by `WatercolorFigure`. Its images
/// (`Resources/figure-part-<part>.png`) and their table (`FigurePartArt`) are written by
/// `tools/watercolor-art/build_figure_parts.py`. The sky, hill, sun, moon, cloud and rain are painted procedurally in the same
/// manner (watercolor fill, a thin dark pencil contour) until she paints them, by `tools/watercolor-art/build_scene_art.py`
/// (`Resources/watercolor-*.png`). The app, the widget and `swift test` read the same files through `Bundle.module`.
enum WatercolorArt {

    /// The drawn figure's height (the PSD's, `FigurePartArt.figureHeight`) as a multiple of the layout's figure box
    /// (`PlaceholderLayout.figureSize`): the painting is all detail, and at the box's own height its face and hands were lost on
    /// Home (the 24 October mock-ups at both sizes). The top of a steep slope still leaves room above the head
    /// (`CanvasMetrics.topMarginY`).
    static let figureHeightShare: CGFloat = 1.2

    /// The figure's drawing box around its ground point (figure space, PSD pixels): 0.8 of its drawn height to either side, 1.3
    /// above and 0.25 below, room for the longest stride, arm swing and lean a pose source gives. The figure's canvas ends here.
    static let figureCanvas: RigRect = {
        let height: Double = FigurePartArt.figureHeight
        return RigRect(x: -0.8 * height, y: -1.3 * height, width: 1.6 * height, height: 1.55 * height)
    }()

    /// Weather art, as multiples of the layout's weather size, centred on the layout's weather centre (the cloud of a
    /// cloudy sky enters from the right and covers half the sun, spec 10.1; the rain falls from under its cloud).
    enum Weather {
        static let sunWidth: CGFloat = 1.9
        static let cloudyCloudWidth: CGFloat = 1.5
        static let cloudyCloudOffset = CGVector(dx: 0.42, dy: 0.18)
        static let rainCloudWidth: CGFloat = 1.8
        static let rainWidth: CGFloat = 1.3
        static let rainOffset = CGVector(dx: -0.05, dy: 0.62)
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
    /// forward. `bookHand` is the point of that hand's part space under the book's lower right, where the five-piece figure
    /// held it; the book follows the hand's strip. Its pencil outline is `bookOutline` PSD pixels, never under
    /// `bookOutlineMinimum` points.
    static let bookSize = CGSize(width: 88, height: 60)
    static let bookHand = CGPoint(x: 50, y: 55)
    static let bookOutline: CGFloat = 4
    static let bookOutlineMinimum: CGFloat = 0.6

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

    /// Every piece of scene art the renderer draws (light files; the dark ones are optional). The moon shows only at night
    /// (D-UI-17), so it has one file.
    static let sceneArtNames: [String] = ["sky-clear", "sky-cloudy", "sky-rain", "hill", "sun", "cloud", "rain", "moon"]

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

    private static func url(for name: String) -> URL? {
        Bundle.module.url(forResource: name, withExtension: "png")
    }

    private static func load(_ name: String) -> CGImage? {
        guard let url = url(for: name), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

// The widget bake's adapter (tools/widget-bake, 4 November 2026; docs/research/2026-11-04-widget-bake.md): from what SceneEngine
// already decided (`SceneParameters`) and what the widget's environment allows, to one baked bank or to the still. Pure:
// Foundation and SceneEngine only, so it builds and is tested on Linux (Adapter/linux-probe.sh) against the real SceneEngine.
// Nothing in App/, Widget/ or Sources/ uses it yet: step 3 of docs/plans/2026-11-02-widget-animation-plan.md moves it in.
//
// It adds no meaning: the bank keys are SceneEngine's own axes (posture, slope tier, body tier and cane, spirit, weather), and
// every difference between what the scene asks for and what a bank shows is reported (`Substitution`), never silent.
import Foundation
import SceneEngine

// MARK: - The manifest

/// The bake's manifest (`widget-bake-manifest.json`, written by tools/widget-bake/widget_bake.py): the fields the widget reads.
/// Unknown fields are ignored, so the bake can add to it.
public struct WidgetBakeManifest: Decodable, Sendable {
    public static let format = "longroad-widget-bake-manifest"
    public static let version = 1

    public let format: String
    public let version: Int
    /// The shutter font every bank's lanes mask with (the MVP's `LongroadBlink-Regular`).
    public let blinkFont: String
    public let fps: Int
    public let lanes: Int
    public let banks: [WidgetBakeBank]

    public init(format: String = WidgetBakeManifest.format, version: Int = WidgetBakeManifest.version,
                blinkFont: String = "LongroadBlink-Regular", fps: Int = 30, lanes: Int = 60, banks: [WidgetBakeBank]) {
        self.format = format
        self.version = version
        self.blinkFont = blinkFont
        self.fps = fps
        self.lanes = lanes
        self.banks = banks
    }

    /// A manifest this reader understands: the format, a version it knows, 30 fps over 60 lanes.
    public var isReadable: Bool { format == Self.format && version <= Self.version && fps == 30 && lanes == 60 }
}

/// One bank of the manifest.
public struct WidgetBakeBank: Decodable, Sendable, Hashable {
    public enum Plan: String, Decodable, Sendable { case a = "A", b = "B" }
    /// `exclusiveLoop`: transparent tiles, each lane open 1/30 s, 30 fonts (plan A walk). `exclusiveOneShot`: transparent tiles,
    /// 60 fonts with one glyph per two-second window, stopped at `Burst.pauseAfterSeconds` (plan A burst). `stackLoop`: the MVP's
    /// opaque stack, 30 fonts (plan B).
    public enum Scheme: String, Decodable, Sendable {
        case exclusiveLoop = "exclusive-loop", exclusiveOneShot = "exclusive-oneshot", stackLoop = "stack-loop"
    }
    public enum Kind: String, Decodable, Sendable { case walk, burst }

    /// The scene the bank was baked for (SceneEngine's axes).
    public struct Scene: Decodable, Sendable, Hashable {
        public let posture: String
        public let slopeTier: String
        public let slopeDegrees: Double
        /// The spirit tier the pose carries (head pitch, foot lift; the one-second loop fixes cadence): "go", "steady", "care",
        /// "recover", the slope tier's own while SceneEngine couples them.
        public let spirit: String
        public let bodyTier: Int
        public let cane: Bool
        /// Plan B: the sky baked into the picture ("clear", "cloudy", "rain", "empty"). Plan A draws the sky live.
        public let sky: String?
        public let burst: String?

        public init(posture: String, slopeTier: String, slopeDegrees: Double, spirit: String, bodyTier: Int, cane: Bool,
                    sky: String? = nil, burst: String? = nil) {
            self.posture = posture
            self.slopeTier = slopeTier
            self.slopeDegrees = slopeDegrees
            self.spirit = spirit
            self.bodyTier = bodyTier
            self.cane = cane
            self.sky = sky
            self.burst = burst
        }
    }

    /// Plan A: where the square tile sits, at the 170 pt reference (scale with the widget's short side / 170).
    public struct Tile: Decodable, Sendable, Hashable {
        public let edgePt: Double
        /// The tile's top-left corner from the figure's ground point at u (x, y; pt, y down).
        public let topLeftFromGroundPointPt: [Double]
        /// Per family, the positions u where the figure's sweep stays inside the widget; nil: nowhere.
        public let uRangeInsideWidget: [String: [Double]?]?

        public init(edgePt: Double, topLeftFromGroundPointPt: [Double], uRangeInsideWidget: [String: [Double]?]? = nil) {
            self.edgePt = edgePt
            self.topLeftFromGroundPointPt = topLeftFromGroundPointPt
            self.uRangeInsideWidget = uRangeInsideWidget
        }
    }

    /// A one-shot's timing: its frames 0...holdFrame, every timer counting from the start minus 60 s and stopped at
    /// `pauseAfterSeconds`, after which `holdFrame` stays.
    public struct Burst: Decodable, Sendable, Hashable {
        public let name: String
        public let holdFrame: Int
        public let windows: Int
        public let pauseAfterSeconds: Double

        public init(name: String, holdFrame: Int, windows: Int, pauseAfterSeconds: Double) {
            self.name = name
            self.holdFrame = holdFrame
            self.windows = windows
            self.pauseAfterSeconds = pauseAfterSeconds
        }
    }

    public let id: String
    public let plan: Plan
    public let scheme: Scheme
    public let kind: Kind
    public let scene: Scene
    public let families: [String]
    /// Plan A: px per pt the tile was drawn at (2 or 3). Plan B: nil (`edge` px pictures).
    public let scale: Int?
    public let edge: Int?
    public let frames: Int
    public let fontPrefix: String?
    /// The bank whose fonts this one plays (the same pictures: the cane key until the cane is painted).
    public let fontsOf: String?
    public let fonts: [String]?
    public let tile: Tile?
    public let burst: Burst?
    /// Whether every check of the bake passed; a bank that did not is never played.
    public let ok: Bool?

    public init(id: String, plan: Plan, scheme: Scheme, kind: Kind, scene: Scene, families: [String], scale: Int? = nil,
                edge: Int? = nil, frames: Int, fontPrefix: String? = nil, fontsOf: String? = nil, fonts: [String]? = nil,
                tile: Tile? = nil, burst: Burst? = nil, ok: Bool? = true) {
        self.id = id
        self.plan = plan
        self.scheme = scheme
        self.kind = kind
        self.scene = scene
        self.families = families
        self.scale = scale
        self.edge = edge
        self.frames = frames
        self.fontPrefix = fontPrefix
        self.fontsOf = fontsOf
        self.fonts = fonts
        self.tile = tile
        self.burst = burst
        self.ok = ok
    }

    /// The fonts a lane plays: lane `i` of 60 uses `fonts[i % fonts.count]` (30 fonts for a loop, 60 for a one-shot).
    public func font(forLane lane: Int) -> String? {
        guard let fonts, !fonts.isEmpty else { return nil }
        return fonts[((lane % fonts.count) + fonts.count) % fonts.count]
    }

    /// Whether the fonts are complete for the scheme: 30 for a loop; 60 for a one-shot.
    public var hasCompleteFonts: Bool {
        guard let fonts else { return false }
        switch scheme {
        case .exclusiveLoop, .stackLoop: return fonts.count == 30 && frames == 30
        case .exclusiveOneShot: return fonts.count == 60 && burst.map { $0.holdFrame + 1 == frames } == true
        }
    }
}

// MARK: - The request and the environment

/// What the widget wants to show: the scene's own motion (a walking figure walks), or a one-shot after a tap ("wave").
public enum WidgetBakeRequest: Hashable, Sendable {
    case motion
    case burst(String)
}

/// What the widget's environment allows, read by the view (`widgetRenderingMode`, `isLuminanceReduced`,
/// `accessibilityReduceMotion`, `showsWidgetContainerBackground`, `widgetFamily`, `displayScale`) and by the provider when it
/// builds the timeline (`ProcessInfo.isLowPowerModeEnabled`). Free of SwiftUI so it can be tested anywhere.
public struct WidgetBakeEnvironment: Hashable, Sendable {
    public enum Family: String, Hashable, Sendable { case systemSmall, systemMedium, other }

    public var family: Family
    /// `widgetRenderingMode == .fullColor`: tinted and clear Home Screens (accented), the Lock Screen and StandBy at night
    /// (vibrant) get the still.
    public var fullColor: Bool
    /// `isLuminanceReduced` (Always-On): "the system doesn't perform animations".
    public var luminanceReduced: Bool
    public var reduceMotion: Bool
    /// `ProcessInfo.isLowPowerModeEnabled` when the timeline was built (the view cannot read it later).
    public var lowPowerMode: Bool
    /// `showsWidgetContainerBackground`: false in StandBy (its background removed), where the widget is scaled about 2.5x and
    /// baked frames look soft (the 2 November research, 4.7; as a StandBy signal, unverified).
    public var containerBackground: Bool
    /// `displayScale`: 2 or 3.
    public var displayScale: Double
    /// Whether the extension registered the plan's fonts (a missing font draws digits).
    public var fontsRegistered: Bool
    /// The plan the build ships: A (tiles) or B (stack).
    public var plan: WidgetBakeBank.Plan

    public init(family: Family = .systemSmall, fullColor: Bool = true, luminanceReduced: Bool = false, reduceMotion: Bool = false,
                lowPowerMode: Bool = false, containerBackground: Bool = true, displayScale: Double = 3, fontsRegistered: Bool = true,
                plan: WidgetBakeBank.Plan = .a) {
        self.family = family
        self.fullColor = fullColor
        self.luminanceReduced = luminanceReduced
        self.reduceMotion = reduceMotion
        self.lowPowerMode = lowPowerMode
        self.containerBackground = containerBackground
        self.displayScale = displayScale
        self.fontsRegistered = fontsRegistered
        self.plan = plan
    }

    /// Full colour, a small widget on a 3x Home Screen, nothing reduced: where a bank can play.
    public static let animatable = WidgetBakeEnvironment()
}

// MARK: - The answer

public enum WidgetBakeSelection: Hashable, Sendable {
    /// Play `bank` (its scene and tile) with the fonts of `fonts` (the same bank, or the one it shares pictures with), the tile
    /// at `figureOpacity`.
    case play(bank: WidgetBakeBank, fonts: WidgetBakeBank, figureOpacity: Double, substitutions: [Substitution])
    /// Draw the existing still scene (`LayeredSceneView` with the same parameters).
    case still(StillReason)

    /// A visible difference between what the scene asks for and what the bank shows, in this order.
    public enum Substitution: Hashable, Sendable {
        /// SceneEngine's body is continuous (`BodyShapeSmoother`); banks exist per tier: the nearest by κ is shown.
        case body(requestedSpineCurvature: Double, shownTier: Int)
        /// The bank's spirit is not the scene's (after LP4 separates them), or the scene's is none of the four tiers (nil).
        case spirit(requested: String?, shown: String)
        /// A burst baked standing, asked for in another posture: its first and last frames are not that posture's still.
        case posture(requested: Posture, shown: String)
        /// Drawn for another screen scale (a 2x burst on a 3x screen is drawn scaled up).
        case scale(requested: Int, shown: Int)
        /// Plan B: the stack bakes the figure at one position and projection.
        case position(requested: Double, shown: Double)
    }

    public enum StillReason: Hashable, Sendable {
        case environment(String)
        case manifestUnreadable
        case sketch(SketchFlags.RawValue)
        /// Plan B's opaque frames cannot fade the figure alone (figure opacity below 1: a wide body-age interval, spec 10.2).
        case translucentFigure(Double)
        case postureHasNoLoop(Posture)
        case noBank(String)
        /// The figure's sweep would leave the widget at this position (the bank's `uRangeInsideWidget`).
        case outsideWidget(Double)
    }
}

// MARK: - The adapter

public enum WidgetBakeAdapter {
    public static let levelBodyTier = 2
    /// The position plan B's stack bakes (the bake's `widget.u`).
    public static let stackPosition = 0.62

    /// Nearest body tier by spine curvature κ (the axis SceneEngine smooths); ties go to the level side.
    public static func bodyTier(for body: BodyShape) -> Int {
        let table = SceneConstants.Scene.Body.spineCurvature
        var best = levelBodyTier
        var bestDistance = Double.infinity
        for (index, kappa) in table.enumerated() {
            let distance = abs(kappa - body.spineCurvature)
            let closerToLevel = abs(index - levelBodyTier) < abs(best - levelBodyTier)
            if distance < bestDistance - 1e-9 || (abs(distance - bestDistance) <= 1e-9 && closerToLevel) {
                best = index
                bestDistance = distance
            }
        }
        return best
    }

    /// The tier name of a spirit equal to one of `SceneConstants.Scene.SpiritByTier`; nil for any other value.
    public static func spiritTier(for spirit: Spirit) -> String? {
        typealias Tiers = SceneConstants.Scene.SpiritByTier
        switch spirit {
        case Tiers.go: return "go"
        case Tiers.steady: return "steady"
        case Tiers.care: return "care"
        case Tiers.recover: return "recover"
        default: return nil
        }
    }

    /// The sky plan B's stack must have baked: the weather, or "empty" for no weather or the empty-sky sketch.
    public static func sky(for parameters: SceneParameters) -> String {
        if parameters.sketch.contains(.emptySky) { return "empty" }
        switch parameters.weather {
        case .clear: return "clear"
        case .cloudy: return "cloudy"
        case .rain: return "rain"
        case nil: return "empty"
        }
    }

    /// Resolution order: the manifest, the environment, the sketch states, the posture, the figure's opacity (plan B), then the
    /// one bank of the plan with the scene's slope tier, body tier and cane (and, for plan B, sky), at the screen's scale (else
    /// the nearest other, reported), whose checks passed and whose fonts are complete. Slope, body tier, cane and sky are never
    /// substituted: a missing combination is the still. A tie between banks goes to the lowest id, so catalog order never
    /// decides.
    public static func select(
        _ parameters: SceneParameters, request: WidgetBakeRequest = .motion, environment: WidgetBakeEnvironment,
        manifest: WidgetBakeManifest
    ) -> WidgetBakeSelection {
        guard manifest.isReadable else { return .still(.manifestUnreadable) }
        if let reason = blocking(environment) { return .still(.environment(reason)) }
        // Sketch states say "today is not known" in line art and dashed ground: a full-colour motion would contradict them.
        let sketchFlags: SketchFlags = [.figureSketch, .dashedGround]
        if !parameters.sketch.isDisjoint(with: sketchFlags) { return .still(.sketch(parameters.sketch.rawValue)) }

        var substitutions: [WidgetBakeSelection.Substitution] = []
        let kind: WidgetBakeBank.Kind
        var burstName: String?
        switch request {
        case .motion:
            guard parameters.posture == .walking else { return .still(.postureHasNoLoop(parameters.posture)) }
            kind = .walk
        case .burst(let name):
            // A burst is baked standing; an upright figure may play it (its ends are the stand, not this posture's still).
            guard parameters.posture == .walking || parameters.posture == .standing else {
                return .still(.postureHasNoLoop(parameters.posture))
            }
            kind = .burst
            burstName = name
        }
        // Written as !(x >= 1) so that NaN also stays still.
        let opaque = parameters.figureOpacity >= 1 - 1e-9
        if environment.plan == .b && !opaque { return .still(.translucentFigure(parameters.figureOpacity)) }
        let opacity: Double = opaque ? 1 : max(0, min(1, parameters.figureOpacity.isFinite ? parameters.figureOpacity : 0))

        let tier = parameters.sketch.contains(.lockedBody) ? levelBodyTier : bodyTier(for: parameters.body)
        let cane = parameters.body.usesCane
        let sky = environment.plan == .b ? sky(for: parameters) : nil
        let family = environment.family.rawValue
        let candidates = manifest.banks.filter { bank in
            bank.plan == environment.plan && bank.kind == kind && bank.scene.burst == burstName
                && bank.scene.slopeTier == parameters.slopeTier.rawValue && bank.scene.bodyTier == tier && bank.scene.cane == cane
                && (sky == nil || bank.scene.sky == sky) && bank.families.contains(family) && bank.ok == true
        }
        let wanted = Int(environment.displayScale.rounded())
        let chosen = candidates.min { lhs, rhs in
            let l = abs((lhs.scale ?? wanted) - wanted), r = abs((rhs.scale ?? wanted) - wanted)
            if l != r { return l < r }
            // Equally near: the sharper one (drawn down, not up), then the id.
            if (lhs.scale ?? 0) != (rhs.scale ?? 0) { return (lhs.scale ?? 0) > (rhs.scale ?? 0) }
            return lhs.id < rhs.id
        }
        let key = "\(environment.plan.rawValue) \(burstName ?? "walk") \(parameters.slopeTier.rawValue) body \(tier)"
            + (cane ? " cane" : "") + (sky.map { " \($0)" } ?? "")
        guard let bank = chosen else { return .still(.noBank(key)) }
        guard let fonts = fontBank(of: bank, in: manifest), fonts.hasCompleteFonts else { return .still(.noBank(key + " (fonts)")) }

        if bank.plan == .a {
            let u = parameters.position
            guard let range = bank.tile?.uRangeInsideWidget?[family] ?? nil, range.count == 2, u >= range[0] - 1e-9,
                  u <= range[1] + 1e-9
            else { return .still(.outsideWidget(u)) }
        }
        if !parameters.sketch.contains(.lockedBody) {
            let shown = SceneConstants.Scene.Body.spineCurvature[tier]
            if abs(parameters.body.spineCurvature - shown) > 1e-9 {
                substitutions.append(.body(requestedSpineCurvature: parameters.body.spineCurvature, shownTier: tier))
            }
        }
        let requestedSpirit = spiritTier(for: parameters.spirit)
        if requestedSpirit != bank.scene.spirit {
            substitutions.append(.spirit(requested: requestedSpirit, shown: bank.scene.spirit))
        }
        if kind == .burst && parameters.posture.rawValue != bank.scene.posture {
            substitutions.append(.posture(requested: parameters.posture, shown: bank.scene.posture))
        }
        if let scale = bank.scale, scale != wanted {
            substitutions.append(.scale(requested: wanted, shown: scale))
        }
        if bank.plan == .b && abs(parameters.position - stackPosition) > 1e-9 {
            substitutions.append(.position(requested: parameters.position, shown: stackPosition))
        }
        return .play(bank: bank, fonts: fonts, figureOpacity: opacity, substitutions: substitutions)
    }

    /// The bank whose fonts `bank` plays: itself, or the one named by `fontsOf` (which must not point further).
    public static func fontBank(of bank: WidgetBakeBank, in manifest: WidgetBakeManifest) -> WidgetBakeBank? {
        guard let other = bank.fontsOf else { return bank }
        guard let target = manifest.banks.first(where: { $0.id == other }), target.fontsOf == nil, target.scheme == bank.scheme,
              target.frames == bank.frames
        else { return nil }
        return target
    }

    private static func blocking(_ environment: WidgetBakeEnvironment) -> String? {
        if environment.reduceMotion { return "reduceMotion" }
        if environment.luminanceReduced { return "luminanceReduced" }
        if !environment.fullColor { return "nonFullColorRendering" }
        if !environment.containerBackground { return "containerBackgroundRemoved" }
        if environment.family == .other { return "family" }
        if environment.plan == .b && environment.family != .systemSmall { return "family" }
        if environment.lowPowerMode { return "lowPowerMode" }
        if !environment.fontsRegistered { return "fontsMissing" }
        return nil
    }
}

// MARK: - Timing and placement

/// The dates a bank's timers count from, and where its tile goes (what the step 3 view needs besides the fonts).
public enum WidgetBakeTiming {
    public static let framesPerSecond = 30.0
    public static let lanes = 60

    /// A loop's reference date: the current minute minus 60 s (the MVP's `RunnerTiming`), so every timer's date is past.
    public static func loopReference(for date: Date) -> Date {
        let minute = (date.timeIntervalSince1970 / 60).rounded(.down) * 60
        return Date(timeIntervalSince1970: minute - 60)
    }

    /// A one-shot's reference date and pause: frame 0 shows at `start`; every timer counts from 60 s before it (a whole minute,
    /// so the windows line up and no timer counts down) and stops at `start + pauseAfterSeconds`, the hold frame from then on.
    public static func burstTimes(start: Date, burst: WidgetBakeBank.Burst) -> (reference: Date, pause: Date) {
        (start.addingTimeInterval(-60), start.addingTimeInterval(burst.pauseAfterSeconds))
    }

    /// Lane `i`'s three dates in the exclusive scheme: its picture timer (R + 1 + i/30) and its two shutters (R + i/30 and
    /// R + (i + 1)/30 − 1), so it is open exactly [i/30, (i + 1)/30) of every two seconds.
    public static func exclusiveLane(_ lane: Int, reference: Date) -> (picture: Date, opens: Date, closes: Date) {
        let step = 1 / framesPerSecond
        let i = Double(lane)
        return (reference.addingTimeInterval(1 + i * step), reference.addingTimeInterval(i * step),
                reference.addingTimeInterval((i + 1) * step - 1))
    }

    /// The tile's frame in the widget (pt, origin top-left): the ground point at u from the widget's own layout
    /// (`PlaceholderLayout.groundPoint(at:)`), the bank's offset and edge scaled by the widget's short side over 170 pt.
    public static func tileFrame(of tile: WidgetBakeBank.Tile, groundPoint: (x: Double, y: Double), shortSide: Double)
        -> (x: Double, y: Double, edge: Double)
    {
        let s = shortSide / 170
        let dx = tile.topLeftFromGroundPointPt.first ?? 0
        let dy = tile.topLeftFromGroundPointPt.count > 1 ? tile.topLeftFromGroundPointPt[1] : 0
        return (groundPoint.x + dx * s, groundPoint.y + dy * s, tile.edgePt * s)
    }
}

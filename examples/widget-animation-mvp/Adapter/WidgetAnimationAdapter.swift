// Sketch, not production code: maps Longroad's existing scene output (SceneEngine.SceneParameters plus
// the widget's rendering environment) to a baked timer-font loop from the animation catalog, with
// explicit fallbacks. It adds no meaning: every input is something SceneEngine already decided.
//
// Lives under examples/ on purpose. It compiles on Linux against the real SceneEngine sources through
// Adapter/linux-probe.sh; nothing in App/, Widget/ or Sources/ imports it.
import Foundation
import SceneEngine

/// The visual inputs a baked loop can carry. Each field is independent: changing one never rewrites
/// another (handoff "Combined changes").
public struct WidgetAnimationKey: Hashable, Sendable, Codable {
    public enum Gait: String, Hashable, Sendable, Codable { case walk, run }
    public enum Sky: String, Hashable, Sendable, Codable { case clear, cloudy, rain, empty }

    public let gait: Gait
    /// Signed road angle in whole degrees (positive uphill). SceneEngine only produces 0, 5, 11, 18.
    public let slopeDegrees: Int
    public let sky: Sky
    /// Body tier 0…4 (index into `SceneConstants.Scene.Body` tables; 2 = level). Cane is separate.
    public let bodyTier: Int
    public let cane: Bool

    public init(gait: Gait, slopeDegrees: Int, sky: Sky, bodyTier: Int, cane: Bool) {
        self.gait = gait
        self.slopeDegrees = slopeDegrees
        self.sky = sky
        self.bodyTier = bodyTier
        self.cane = cane
    }
}

/// One baked loop as listed in the catalog written by `Tools/bake_runner_fonts.py --banks`.
public struct WidgetAnimationBank: Hashable, Sendable, Codable {
    public let id: String
    public let gait: WidgetAnimationKey.Gait
    public let slopeDegrees: Int
    public let sky: WidgetAnimationKey.Sky
    /// Absent in the prototype catalog: only the level body has art. Decodes as tier 2 without cane.
    public let bodyTier: Int
    public let cane: Bool
    public let fontPrefix: String
    public let fonts: [String]
    public let poster: String

    public var key: WidgetAnimationKey {
        WidgetAnimationKey(gait: gait, slopeDegrees: slopeDegrees, sky: sky, bodyTier: bodyTier, cane: cane)
    }

    private enum CodingKeys: String, CodingKey {
        case id, gait, slopeDegrees, sky, bodyTier, cane, fontPrefix, fonts, poster
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        gait = try c.decode(WidgetAnimationKey.Gait.self, forKey: .gait)
        slopeDegrees = try c.decode(Int.self, forKey: .slopeDegrees)
        sky = try c.decode(WidgetAnimationKey.Sky.self, forKey: .sky)
        bodyTier = try c.decodeIfPresent(Int.self, forKey: .bodyTier) ?? WidgetAnimationAdapter.levelBodyTier
        cane = try c.decodeIfPresent(Bool.self, forKey: .cane) ?? false
        fontPrefix = try c.decode(String.self, forKey: .fontPrefix)
        fonts = try c.decode([String].self, forKey: .fonts)
        poster = try c.decode(String.self, forKey: .poster)
    }

    public init(id: String, key: WidgetAnimationKey, fontPrefix: String, fonts: [String], poster: String) {
        self.id = id
        gait = key.gait
        slopeDegrees = key.slopeDegrees
        sky = key.sky
        bodyTier = key.bodyTier
        cane = key.cane
        self.fontPrefix = fontPrefix
        self.fonts = fonts
        self.poster = poster
    }
}

public struct WidgetAnimationCatalog: Sendable, Codable {
    public let framesPerLoop: Int
    public let blinkFont: String
    public let banks: [WidgetAnimationBank]

    public init(framesPerLoop: Int, blinkFont: String, banks: [WidgetAnimationBank]) {
        self.framesPerLoop = framesPerLoop
        self.blinkFont = blinkFont
        self.banks = banks
    }
}

/// What the widget environment allows. Filled from `@Environment` values in the view and
/// `ProcessInfo.isLowPowerModeEnabled`; the adapter stays free of SwiftUI so it can be tested anywhere.
public struct WidgetAnimationEnvironment: Hashable, Sendable {
    public var reduceMotion: Bool
    /// `isLuminanceReduced` (Always-On / StandBy night): timers tick slowly there, show a still.
    public var luminanceReduced: Bool
    /// `widgetRenderingMode == .fullColor`. Opaque picture fonts cannot be split into the accented
    /// figure / backdrop layers the production widget uses, so tinted and vibrant modes get the still.
    public var fullColor: Bool
    public var lowPowerMode: Bool
    /// Whether the extension bundle registered the catalog's fonts (a missing font draws digits).
    public var fontsRegistered: Bool

    public init(reduceMotion: Bool, luminanceReduced: Bool, fullColor: Bool, lowPowerMode: Bool, fontsRegistered: Bool) {
        self.reduceMotion = reduceMotion
        self.luminanceReduced = luminanceReduced
        self.fullColor = fullColor
        self.lowPowerMode = lowPowerMode
        self.fontsRegistered = fontsRegistered
    }

    public static let animatable = WidgetAnimationEnvironment(
        reduceMotion: false, luminanceReduced: false, fullColor: true, lowPowerMode: false, fontsRegistered: true
    )
}

/// The adapter's answer. `.still` means: draw the existing production still scene (LayeredSceneView with
/// the same SceneParameters), which already handles every posture, sketch flag and rendering mode.
public enum WidgetAnimationSelection: Hashable, Sendable {
    case loop(bank: WidgetAnimationBank, substitutions: [Substitution])
    case still(reason: StillReason)

    /// A visible difference between what SceneEngine asked for and what the loop shows. Only slope
    /// rounding within `slopeToleranceDegrees` is allowed; it is reported, never silent.
    public enum Substitution: Hashable, Sendable {
        case slope(requested: Int, shown: Int)
    }

    public enum StillReason: Hashable, Sendable {
        case environment(String)
        case postureHasNoLoop(Posture)
        case sketch(SketchFlags.RawValue)
        case noBank(WidgetAnimationKey)
    }
}

public enum WidgetAnimationAdapter {
    public static let levelBodyTier = 2
    /// The largest slope rounding the adapter accepts before falling back to the still scene.
    public static let slopeToleranceDegrees = 2

    /// Pure mapping from SceneEngine's output to a catalog request. Nil when the posture has no loop.
    public static func requestedKey(for parameters: SceneParameters) -> WidgetAnimationKey? {
        let gait: WidgetAnimationKey.Gait
        switch parameters.posture {
        case .walking: gait = .walk
        case .running: gait = .run
        case .standing, .reading, .resting: return nil
        }
        let sky: WidgetAnimationKey.Sky
        if parameters.sketch.contains(.emptySky) {
            sky = .empty
        } else {
            switch parameters.weather {
            case .clear: sky = .clear
            case .cloudy: sky = .cloudy
            case .rain: sky = .rain
            case nil: sky = .empty
            }
        }
        let bodyTier = parameters.sketch.contains(.lockedBody) ? levelBodyTier : bodyTier(for: parameters.body)
        return WidgetAnimationKey(
            gait: gait,
            slopeDegrees: Int(parameters.slopeDegrees.rounded()),
            sky: sky,
            bodyTier: bodyTier,
            cane: parameters.body.usesCane
        )
    }

    /// Nearest tier by spine curvature κ, the axis SceneEngine smooths; ties go to the level side.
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

    /// Resolution order: environment, sketch state, posture, then an exact catalog match, then a match
    /// that differs only in slope by at most `slopeToleranceDegrees`. Body, cane, gait and sky are never
    /// substituted: a missing combination is a still scene, not a different person or sky.
    public static func select(
        _ parameters: SceneParameters,
        environment: WidgetAnimationEnvironment,
        catalog: WidgetAnimationCatalog
    ) -> WidgetAnimationSelection {
        if let reason = blockingEnvironment(environment) { return .still(reason: .environment(reason)) }
        // Sketch states say "today is not known" through line art and dashed ground; a full-colour
        // loop would contradict that, so they stay on the still renderer.
        let sketchFlags: SketchFlags = [.figureSketch, .dashedGround]
        if !parameters.sketch.isDisjoint(with: sketchFlags) {
            return .still(reason: .sketch(parameters.sketch.rawValue))
        }
        guard let key = requestedKey(for: parameters) else {
            return .still(reason: .postureHasNoLoop(parameters.posture))
        }
        if let exact = catalog.banks.first(where: { $0.key == key }), exact.fonts.count == catalog.framesPerLoop {
            return .loop(bank: exact, substitutions: [])
        }
        let candidates = catalog.banks.filter { bank in
            bank.gait == key.gait && bank.sky == key.sky && bank.bodyTier == key.bodyTier && bank.cane == key.cane
                && bank.fonts.count == catalog.framesPerLoop
                && abs(bank.slopeDegrees - key.slopeDegrees) <= slopeToleranceDegrees
                && (bank.slopeDegrees.signum() == key.slopeDegrees.signum() || bank.slopeDegrees == 0 || key.slopeDegrees == 0)
        }
        let nearest = candidates.min { lhs, rhs in
            let l = abs(lhs.slopeDegrees - key.slopeDegrees), r = abs(rhs.slopeDegrees - key.slopeDegrees)
            return l != r ? l < r : lhs.slopeDegrees < rhs.slopeDegrees
        }
        guard let bank = nearest else { return .still(reason: .noBank(key)) }
        return .loop(bank: bank, substitutions: [.slope(requested: key.slopeDegrees, shown: bank.slopeDegrees)])
    }

    private static func blockingEnvironment(_ environment: WidgetAnimationEnvironment) -> String? {
        if environment.reduceMotion { return "reduceMotion" }
        if environment.luminanceReduced { return "luminanceReduced" }
        if !environment.fullColor { return "nonFullColorRendering" }
        if environment.lowPowerMode { return "lowPowerMode" }
        if !environment.fontsRegistered { return "fontsMissing" }
        return nil
    }
}

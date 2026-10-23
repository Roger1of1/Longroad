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
    /// The four `SceneConstants.Scene.SpiritByTier` values. Not part of the key: a loop can only bake one
    /// spirit pose, and a bank that does not show the requested one is reported (`Substitution.spirit`).
    public enum SpiritTier: String, Hashable, Sendable, Codable { case go, steady, care, recover }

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
    /// The spirit whose head pitch and foot lift the loop was baked with. Absent (nil) in the prototype
    /// catalog: the rig draws one fixed pose, which is no SceneEngine spirit tier.
    public let spirit: WidgetAnimationKey.SpiritTier?
    /// A size reference (the installed fixed runner), never selected: it is drawn by `renderFrame`, not by
    /// the slope rig the contact check measures, and it shares its key with the rig's level run.
    public let legacy: Bool
    public let fontPrefix: String
    public let fonts: [String]
    public let poster: String

    public var key: WidgetAnimationKey {
        WidgetAnimationKey(gait: gait, slopeDegrees: slopeDegrees, sky: sky, bodyTier: bodyTier, cane: cane)
    }

    private enum CodingKeys: String, CodingKey {
        case id, gait, slopeDegrees, sky, bodyTier, cane, spirit, legacy, fontPrefix, fonts, poster
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        gait = try c.decode(WidgetAnimationKey.Gait.self, forKey: .gait)
        slopeDegrees = try c.decode(Int.self, forKey: .slopeDegrees)
        sky = try c.decode(WidgetAnimationKey.Sky.self, forKey: .sky)
        bodyTier = try c.decodeIfPresent(Int.self, forKey: .bodyTier) ?? WidgetAnimationAdapter.levelBodyTier
        cane = try c.decodeIfPresent(Bool.self, forKey: .cane) ?? false
        spirit = try c.decodeIfPresent(WidgetAnimationKey.SpiritTier.self, forKey: .spirit)
        legacy = try c.decodeIfPresent(Bool.self, forKey: .legacy) ?? false
        fontPrefix = try c.decode(String.self, forKey: .fontPrefix)
        fonts = try c.decode([String].self, forKey: .fonts)
        poster = try c.decode(String.self, forKey: .poster)
    }

    public init(
        id: String, key: WidgetAnimationKey, fontPrefix: String, fonts: [String], poster: String,
        spirit: WidgetAnimationKey.SpiritTier? = nil, legacy: Bool = false
    ) {
        self.id = id
        gait = key.gait
        slopeDegrees = key.slopeDegrees
        sky = key.sky
        bodyTier = key.bodyTier
        cane = key.cane
        self.spirit = spirit
        self.legacy = legacy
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
    /// `widgetFamily == .systemSmall` (StandBy uses systemSmall too). Banks are square; systemMedium
    /// (about 2:1) and the accessory families get the still until they have banks of their own.
    public var squareSmallFamily: Bool

    public init(
        reduceMotion: Bool, luminanceReduced: Bool, fullColor: Bool, lowPowerMode: Bool, fontsRegistered: Bool,
        squareSmallFamily: Bool
    ) {
        self.reduceMotion = reduceMotion
        self.luminanceReduced = luminanceReduced
        self.fullColor = fullColor
        self.lowPowerMode = lowPowerMode
        self.fontsRegistered = fontsRegistered
        self.squareSmallFamily = squareSmallFamily
    }

    public static let animatable = WidgetAnimationEnvironment(
        reduceMotion: false, luminanceReduced: false, fullColor: true, lowPowerMode: false, fontsRegistered: true,
        squareSmallFamily: true
    )
}

/// The adapter's answer. `.still` means: draw the existing production still scene (LayeredSceneView with
/// the same SceneParameters), which already handles every posture, sketch flag and rendering mode.
public enum WidgetAnimationSelection: Hashable, Sendable {
    case loop(bank: WidgetAnimationBank, substitutions: [Substitution])
    case still(reason: StillReason)

    /// A visible difference between what SceneEngine asked for and what the loop shows. Each one is
    /// reported, never silent; they are listed in this order (slope, body, spirit).
    public enum Substitution: Hashable, Sendable {
        /// Slope rounded to a bank at most `slopeToleranceDegrees` away, never across level.
        case slope(requested: Int, shown: Int)
        /// SceneEngine's body is continuous (`BodyShapeSmoother` interpolates κ, σ and ρ between the tier
        /// nodes); loops exist per tier only, so an off-node body is shown as its nearest tier.
        case body(requestedSpineCurvature: Double, shownTier: Int)
        /// The loop does not carry the requested spirit (head pitch, foot lift; cadence is fixed by the
        /// one-second loop in any case). `requested` is nil when SceneParameters.spirit is none of the four
        /// tiers (for example a future neutral or unknown state); `shown` is nil for the rig's fixed pose.
        case spirit(requested: WidgetAnimationKey.SpiritTier?, shown: WidgetAnimationKey.SpiritTier?)
    }

    public enum StillReason: Hashable, Sendable {
        case environment(String)
        case postureHasNoLoop(Posture)
        case sketch(SketchFlags.RawValue)
        /// Figure opacity below 1 says the body age is uncertain (spec 10.2). Baked frames are opaque and
        /// flatten figure and backdrop, so the figure cannot be faded on its own.
        case translucentFigure(Double)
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

    /// Nearest tier by spine curvature κ, the axis SceneEngine smooths; ties go to the level side. An
    /// off-node body (anything between the tier centres) is reported by `select` as `Substitution.body`.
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

    /// The tier whose `SceneConstants.Scene.SpiritByTier` value equals `spirit`; nil for any other value.
    public static func spiritTier(for spirit: Spirit) -> WidgetAnimationKey.SpiritTier? {
        typealias Tiers = SceneConstants.Scene.SpiritByTier
        switch spirit {
        case Tiers.go: return .go
        case Tiers.steady: return .steady
        case Tiers.care: return .care
        case Tiers.recover: return .recover
        default: return nil
        }
    }

    /// Resolution order: environment (including the widget family), sketch state, figure opacity, posture,
    /// then an exact catalog match, then a match that differs only in slope by at most
    /// `slopeToleranceDegrees` (nearest, then the level side, then uphill). Banks still tied are ordered by
    /// the requested spirit, then bank id. Gait, sky, body tier and cane are never substituted: a missing
    /// combination is a still scene, not a different person or sky. Within a loop, three differences are
    /// allowed and reported: slope rounding, the continuous body rounded to its nearest tier, and a spirit
    /// the bank was not baked with. Legacy and incomplete banks are never selected.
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
        // Written as !(x >= 1) so that NaN also stays on the still renderer.
        if !(parameters.figureOpacity >= 1 - 1e-9) {
            return .still(reason: .translucentFigure(parameters.figureOpacity))
        }
        guard let key = requestedKey(for: parameters) else {
            return .still(reason: .postureHasNoLoop(parameters.posture))
        }
        let selectable = catalog.banks.filter { !$0.legacy && $0.fonts.count == catalog.framesPerLoop }
        let requestedSpirit = spiritTier(for: parameters.spirit)
        let exacts = selectable.filter { $0.key == key }
        if let exact = exacts.min(by: { spiritPreferred($0, $1, requested: requestedSpirit) }) {
            return .loop(bank: exact, substitutions: reported(parameters, key: key, bank: exact, spirit: requestedSpirit))
        }
        let candidates = selectable.filter { bank in
            bank.gait == key.gait && bank.sky == key.sky && bank.bodyTier == key.bodyTier && bank.cane == key.cane
                && abs(bank.slopeDegrees - key.slopeDegrees) <= slopeToleranceDegrees
                && slopeSideAllowed(bank: bank.slopeDegrees, requested: key.slopeDegrees)
        }
        let nearest = candidates.min { lhs, rhs in
            let l = abs(lhs.slopeDegrees - key.slopeDegrees), r = abs(rhs.slopeDegrees - key.slopeDegrees)
            if l != r { return l < r }
            // Ties go to the level side, then uphill, then the requested spirit and bank id.
            if abs(lhs.slopeDegrees) != abs(rhs.slopeDegrees) { return abs(lhs.slopeDegrees) < abs(rhs.slopeDegrees) }
            if lhs.slopeDegrees != rhs.slopeDegrees { return lhs.slopeDegrees > rhs.slopeDegrees }
            return spiritPreferred(lhs, rhs, requested: requestedSpirit)
        }
        guard let bank = nearest else { return .still(reason: .noBank(key)) }
        return .loop(bank: bank, substitutions: reported(parameters, key: key, bank: bank, spirit: requestedSpirit))
    }

    /// Order among banks the slope rules cannot separate, which the bake allows when they differ only in
    /// spirit: the bank baked with the requested spirit first, then the lowest bank id, so catalog order
    /// never decides.
    private static func spiritPreferred(
        _ lhs: WidgetAnimationBank, _ rhs: WidgetAnimationBank, requested: WidgetAnimationKey.SpiritTier?
    ) -> Bool {
        let l = requested != nil && lhs.spirit == requested, r = requested != nil && rhs.spirit == requested
        if l != r { return l }
        return lhs.id < rhs.id
    }

    /// Slope rounding never crosses level, and a downhill bank answers only a downhill request: SceneEngine
    /// gives downhill no meaning, so a level request must not be shown going down.
    private static func slopeSideAllowed(bank: Int, requested: Int) -> Bool {
        if bank < 0 { return requested < 0 }
        if requested < 0 { return bank == 0 }
        return true
    }

    private static func reported(
        _ parameters: SceneParameters,
        key: WidgetAnimationKey,
        bank: WidgetAnimationBank,
        spirit requestedSpirit: WidgetAnimationKey.SpiritTier?
    ) -> [WidgetAnimationSelection.Substitution] {
        var substitutions: [WidgetAnimationSelection.Substitution] = []
        if bank.slopeDegrees != key.slopeDegrees {
            substitutions.append(.slope(requested: key.slopeDegrees, shown: bank.slopeDegrees))
        }
        if !parameters.sketch.contains(.lockedBody) {
            let shownKappa = SceneConstants.Scene.Body.spineCurvature[key.bodyTier]
            if abs(parameters.body.spineCurvature - shownKappa) > 1e-9 {
                substitutions.append(.body(requestedSpineCurvature: parameters.body.spineCurvature, shownTier: key.bodyTier))
            }
        }
        if requestedSpirit == nil || bank.spirit != requestedSpirit {
            substitutions.append(.spirit(requested: requestedSpirit, shown: bank.spirit))
        }
        return substitutions
    }

    private static func blockingEnvironment(_ environment: WidgetAnimationEnvironment) -> String? {
        if environment.reduceMotion { return "reduceMotion" }
        if environment.luminanceReduced { return "luminanceReduced" }
        if !environment.fullColor { return "nonFullColorRendering" }
        if !environment.squareSmallFamily { return "family" }
        if environment.lowPowerMode { return "lowPowerMode" }
        if !environment.fontsRegistered { return "fontsMissing" }
        return nil
    }
}

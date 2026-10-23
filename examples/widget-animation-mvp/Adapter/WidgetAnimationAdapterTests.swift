// Tests for the adapter sketch. Run with Adapter/linux-probe.sh (Linux or macOS); not part of the
// repository's test targets.
import Foundation
@testable import SceneEngine
import Testing

@testable import WidgetAnimationAdapter

private func parameters(
    slope: SlopeTier = .gentle,
    weather: Weather? = .clear,
    body: BodyShape = .level,
    posture: Posture = .walking,
    sketch: SketchFlags = [],
    spirit: Spirit = SceneConstants.Scene.SpiritByTier.steady,
    figureOpacity: Double = 1
) -> SceneParameters {
    SceneParameters(
        slopeTier: slope, position: 0.4, projectedPosition: nil, weather: weather, body: body,
        spirit: spirit, posture: posture, keyframePhase: 0,
        sketch: sketch, figureOpacity: figureOpacity, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )
}

/// Test banks declare the Steady spirit the default parameters ask for, so exact matches report nothing.
private func bank(_ id: String, _ gait: WidgetAnimationKey.Gait, _ slope: Int, _ sky: WidgetAnimationKey.Sky,
                  bodyTier: Int = 2, cane: Bool = false, frames: Int = 30,
                  spirit: WidgetAnimationKey.SpiritTier? = .steady, legacy: Bool = false) -> WidgetAnimationBank {
    let key = WidgetAnimationKey(gait: gait, slopeDegrees: slope, sky: sky, bodyTier: bodyTier, cane: cane)
    return WidgetAnimationBank(id: id, key: key, fontPrefix: "P\(id)", fonts: (0..<frames).map { "P\(id)\($0)-Regular" },
                               poster: "\(id)/frame-00.png", spirit: spirit, legacy: legacy)
}

private func makeCatalog(_ banks: [WidgetAnimationBank]) -> WidgetAnimationCatalog {
    WidgetAnimationCatalog(framesPerLoop: 30, blinkFont: "LongroadBlink-Regular", banks: banks)
}

private let catalog = WidgetAnimationCatalog(framesPerLoop: 30, blinkFont: "LongroadBlink-Regular", banks: [
    bank("walk-f00-clear", .walk, 0, .clear),
    bank("walk-u05-clear", .walk, 5, .clear),
    bank("walk-u11-cloudy", .walk, 11, .cloudy),
    bank("walk-u18-rain", .walk, 18, .rain),
    bank("run-u11-clear", .run, 11, .clear),
    bank("walk-u06-clear-old", .walk, 6, .clear, bodyTier: 4, cane: true),
])

@Test func walkingOnGentleClearIsAnExactLoop() {
    let selection = WidgetAnimationAdapter.select(parameters(), environment: .animatable, catalog: catalog)
    #expect(selection == .loop(bank: catalog.banks[1], substitutions: []))
}

@Test func slopeWithinToleranceIsSubstitutedAndReported() {
    let old = BodyShape(spineCurvature: 0.5, strideScale: 0.7, backpackWeight: 1, usesCane: true)
    let selection = WidgetAnimationAdapter.select(parameters(body: old), environment: .animatable, catalog: catalog)
    #expect(selection == .loop(bank: catalog.banks[5], substitutions: [.slope(requested: 5, shown: 6)]))
}

@Test func missingSkyIsNeverReplacedByAnotherSky() {
    // Uphill (11°) exists only with clouds for walking; a rainy request must not borrow it.
    let selection = WidgetAnimationAdapter.select(parameters(slope: .uphill, weather: .rain), environment: .animatable, catalog: catalog)
    let key = WidgetAnimationKey(gait: .walk, slopeDegrees: 11, sky: .rain, bodyTier: 2, cane: false)
    #expect(selection == .still(reason: .noBank(key)))
}

@Test func missingBodyIsNeverReplacedByTheLevelBody() {
    let older = BodyShape(spineCurvature: 0.35, strideScale: 0.85, backpackWeight: 0.9, usesCane: false)
    let selection = WidgetAnimationAdapter.select(parameters(body: older), environment: .animatable, catalog: catalog)
    let key = WidgetAnimationKey(gait: .walk, slopeDegrees: 5, sky: .clear, bodyTier: 3, cane: false)
    #expect(selection == .still(reason: .noBank(key)))
}

@Test func lockedBodyUsesTheLevelTier() {
    let older = BodyShape(spineCurvature: 0.35, strideScale: 0.85, backpackWeight: 0.9, usesCane: false)
    let selection = WidgetAnimationAdapter.select(parameters(body: older, sketch: .lockedBody), environment: .animatable, catalog: catalog)
    #expect(selection == .loop(bank: catalog.banks[1], substitutions: []))
}

@Test func stillPosturesNeverLoop() {
    for posture in [Posture.standing, .reading, .resting] {
        let selection = WidgetAnimationAdapter.select(parameters(posture: posture), environment: .animatable, catalog: catalog)
        #expect(selection == .still(reason: .postureHasNoLoop(posture)))
    }
}

@Test func sketchStatesStayOnTheStillRenderer() {
    for flags in [SketchFlags.figureSketch, .dashedGround] {
        let selection = WidgetAnimationAdapter.select(parameters(sketch: flags), environment: .animatable, catalog: catalog)
        #expect(selection == .still(reason: .sketch(flags.rawValue)))
    }
}

@Test func emptySkyNeedsAnEmptySkyBank() {
    let selection = WidgetAnimationAdapter.select(parameters(weather: nil), environment: .animatable, catalog: catalog)
    let key = WidgetAnimationKey(gait: .walk, slopeDegrees: 5, sky: .empty, bodyTier: 2, cane: false)
    #expect(selection == .still(reason: .noBank(key)))
}

@Test func environmentBlocksAnimationFirst() {
    var environment = WidgetAnimationEnvironment.animatable
    environment.reduceMotion = true
    #expect(WidgetAnimationAdapter.select(parameters(), environment: environment, catalog: catalog) == .still(reason: .environment("reduceMotion")))
    environment = .animatable
    environment.fullColor = false
    #expect(WidgetAnimationAdapter.select(parameters(), environment: environment, catalog: catalog) == .still(reason: .environment("nonFullColorRendering")))
    environment = .animatable
    environment.fontsRegistered = false
    #expect(WidgetAnimationAdapter.select(parameters(), environment: environment, catalog: catalog) == .still(reason: .environment("fontsMissing")))
    environment = .animatable
    environment.luminanceReduced = true
    #expect(WidgetAnimationAdapter.select(parameters(), environment: environment, catalog: catalog) == .still(reason: .environment("luminanceReduced")))
    environment = .animatable
    environment.lowPowerMode = true
    #expect(WidgetAnimationAdapter.select(parameters(), environment: environment, catalog: catalog) == .still(reason: .environment("lowPowerMode")))
}

@Test func systemMediumAndOtherFamiliesGetTheStill() {
    // Banks are square; systemMedium is about 2:1.
    var environment = WidgetAnimationEnvironment.animatable
    environment.squareSmallFamily = false
    #expect(WidgetAnimationAdapter.select(parameters(), environment: environment, catalog: catalog) == .still(reason: .environment("family")))
}

@Test func environmentOutranksSketchAndPosture() {
    var environment = WidgetAnimationEnvironment.animatable
    environment.reduceMotion = true
    for scene in [parameters(posture: .reading), parameters(sketch: .figureSketch)] {
        #expect(WidgetAnimationAdapter.select(scene, environment: environment, catalog: catalog) == .still(reason: .environment("reduceMotion")))
    }
}

@Test func incompleteBankIsNeverPlayed() {
    // A bank missing a frame is neither an exact match nor a slope substitute.
    let partial = makeCatalog([bank("walk-u05-clear", .walk, 5, .clear, frames: 29), bank("walk-u06-clear", .walk, 6, .clear, frames: 29)])
    let key = WidgetAnimationKey(gait: .walk, slopeDegrees: 5, sky: .clear, bodyTier: 2, cane: false)
    #expect(WidgetAnimationAdapter.select(parameters(), environment: .animatable, catalog: partial) == .still(reason: .noBank(key)))
}

@Test func emptySkyFlagOverridesAReportedWeather() {
    let selection = WidgetAnimationAdapter.select(parameters(weather: .clear, sketch: .emptySky), environment: .animatable, catalog: catalog)
    let key = WidgetAnimationKey(gait: .walk, slopeDegrees: 5, sky: .empty, bodyTier: 2, cane: false)
    #expect(selection == .still(reason: .noBank(key)))
}

@Test func translucentFigureStaysOnTheStillRenderer() {
    // A wide age interval fades the figure (spec 10.2); opaque baked frames cannot.
    let floor = SceneConstants.Scene.Opacity.floor
    #expect(WidgetAnimationAdapter.select(parameters(figureOpacity: floor), environment: .animatable, catalog: catalog)
        == .still(reason: .translucentFigure(floor)))
    let nan = WidgetAnimationAdapter.select(parameters(figureOpacity: .nan), environment: .animatable, catalog: catalog)
    guard case .still(reason: .translucentFigure) = nan else {
        Issue.record("NaN opacity should stay on the still renderer, got \(nan)")
        return
    }
}

@Test func bodyBetweenTiersIsRoundedAndReported() {
    // Smoothed Δ = +1.0 lies between the level and first older node: κ 0.23 is drawn by the still scene,
    // the loop shows the level body, and says so.
    let between = BodyShape(spineCurvature: 0.23, strideScale: 0.94, backpackWeight: 0.78, usesCane: false)
    let selection = WidgetAnimationAdapter.select(parameters(body: between), environment: .animatable, catalog: catalog)
    #expect(selection == .loop(bank: catalog.banks[1], substitutions: [.body(requestedSpineCurvature: 0.23, shownTier: 2)]))
}

@Test func levelWithPeersCanRoundToTheOldestTier() {
    // Δ = +3.8 counts as level with peers (R-P7-33: |Δ| ≤ 4), but κ 0.428 is nearest the oldest node.
    // The tier-4 no-cane loop answers and the rounding is reported, never silent.
    let shape = BodyShapeSmoother.interpolatedShape(delta: 3.8, usesCane: false)
    #expect(WidgetAnimationAdapter.bodyTier(for: shape) == 4)
    let old = bank("walk-u05-clear-t4", .walk, 5, .clear, bodyTier: 4)
    let selection = WidgetAnimationAdapter.select(parameters(body: shape), environment: .animatable, catalog: makeCatalog([old]))
    #expect(selection == .loop(bank: old, substitutions: [.body(requestedSpineCurvature: shape.spineCurvature, shownTier: 4)]))
}

@Test func levelRequestIsNeverShownGoingDownhill() {
    let down = bank("walk-d02-clear", .walk, -2, .clear), up = bank("walk-u02-clear", .walk, 2, .clear)
    let both = WidgetAnimationAdapter.select(parameters(slope: .flat), environment: .animatable, catalog: makeCatalog([down, up]))
    #expect(both == .loop(bank: up, substitutions: [.slope(requested: 0, shown: 2)]))
    let onlyDown = WidgetAnimationAdapter.select(parameters(slope: .flat), environment: .animatable, catalog: makeCatalog([down]))
    #expect(onlyDown == .still(reason: .noBank(WidgetAnimationKey(gait: .walk, slopeDegrees: 0, sky: .clear, bodyTier: 2, cane: false))))
}

@Test func legacyBankIsNeverSelected() {
    let legacy = bank("walk-u05-clear-legacy", .walk, 5, .clear, legacy: true)
    let key = WidgetAnimationKey(gait: .walk, slopeDegrees: 5, sky: .clear, bodyTier: 2, cane: false)
    #expect(WidgetAnimationAdapter.select(parameters(), environment: .animatable, catalog: makeCatalog([legacy])) == .still(reason: .noBank(key)))
}

@Test func mixedSlopeAndSpiritIsReportedNotHidden() {
    // After LP4 slope and spirit can differ: a steep rainy day with Go spirit. A Steady-only catalog
    // shows the steep loop and reports that the spirit is not the requested one.
    let steep = parameters(slope: .steep, weather: .rain, spirit: SceneConstants.Scene.SpiritByTier.go)
    #expect(WidgetAnimationAdapter.select(steep, environment: .animatable, catalog: catalog)
        == .loop(bank: catalog.banks[3], substitutions: [.spirit(requested: .go, shown: .steady)]))
    // With a Go bank for the same key, that bank answers exactly.
    let go = bank("walk-u18-rain-go", .walk, 18, .rain, spirit: .go)
    let both = makeCatalog([catalog.banks[3], go])
    #expect(WidgetAnimationAdapter.select(steep, environment: .animatable, catalog: both) == .loop(bank: go, substitutions: []))
    // Recover on a gentle slope against the Steady bank.
    let gentle = parameters(spirit: SceneConstants.Scene.SpiritByTier.recover)
    #expect(WidgetAnimationAdapter.select(gentle, environment: .animatable, catalog: catalog)
        == .loop(bank: catalog.banks[1], substitutions: [.spirit(requested: .recover, shown: .steady)]))
}

@Test func spiritTiesNeverDependOnCatalogOrder() {
    // The bake allows banks that share gait, slope, sky, body and cane and differ only in spirit.
    // Slope rounding: the bank at the substituted slope with the requested spirit answers.
    let go6 = bank("walk-u06-clear-go", .walk, 6, .clear, spirit: .go)
    let steady6 = bank("walk-u06-clear-steady", .walk, 6, .clear, spirit: .steady)
    let goRequest = parameters(spirit: SceneConstants.Scene.SpiritByTier.go)
    for banks in [[go6, steady6], [steady6, go6]] {
        let sixes = makeCatalog(banks)
        #expect(WidgetAnimationAdapter.select(parameters(), environment: .animatable, catalog: sixes)
            == .loop(bank: steady6, substitutions: [.slope(requested: 5, shown: 6)]))
        #expect(WidgetAnimationAdapter.select(goRequest, environment: .animatable, catalog: sixes)
            == .loop(bank: go6, substitutions: [.slope(requested: 5, shown: 6)]))
    }
    // Exact key without the requested spirit: the lowest bank id answers in either order.
    let go5 = bank("walk-u05-clear-go", .walk, 5, .clear, spirit: .go)
    let care5 = bank("walk-u05-clear-care", .walk, 5, .clear, spirit: .care)
    for banks in [[go5, care5], [care5, go5]] {
        #expect(WidgetAnimationAdapter.select(parameters(), environment: .animatable, catalog: makeCatalog(banks))
            == .loop(bank: care5, substitutions: [.spirit(requested: .steady, shown: .care)]))
    }
}

@Test func spiritOutsideTheFourTiersIsAlwaysReported() {
    // Stand-in for a future neutral or unknown current-energy state (LP4): it matches no baked tier.
    let unknown = Spirit(eyeBrightness: 0.7, headPitchDegrees: 0, footLift: 0.7, cadenceScale: 1)
    let selection = WidgetAnimationAdapter.select(parameters(spirit: unknown), environment: .animatable, catalog: catalog)
    #expect(selection == .loop(bank: catalog.banks[1], substitutions: [.spirit(requested: nil, shown: .steady)]))
}

@Test func bodyTiersFollowTheSceneEngineTable() {
    let kappas = SceneConstants.Scene.Body.spineCurvature
    for (index, kappa) in kappas.enumerated() {
        let body = BodyShape(spineCurvature: kappa, strideScale: 1, backpackWeight: 0.7, usesCane: false)
        #expect(WidgetAnimationAdapter.bodyTier(for: body) == index)
    }
    #expect(WidgetAnimationAdapter.bodyTier(for: .level) == WidgetAnimationAdapter.levelBodyTier)
}

@Test func prototypeCatalogDecodes() throws {
    // linux-probe.sh copies the sources, so it passes the catalog's real location.
    let url = ProcessInfo.processInfo.environment["WIDGET_ANIMATION_CATALOG"].map { URL(fileURLWithPath: $0) }
        ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../Evidence/slope-banks/scene-catalog.json")
    let data = try Data(contentsOf: url)
    let decoded = try JSONDecoder().decode(WidgetAnimationCatalog.self, from: data)
    #expect(decoded.framesPerLoop == 30)
    #expect(decoded.banks.count == 9)
    #expect(decoded.banks.allSatisfy { $0.bodyTier == 2 && !$0.cane && $0.spirit == nil && $0.fonts.count == 30 })
    #expect(decoded.banks.filter(\.legacy).map(\.id) == ["run-f00-clear-legacy"])
    // The prototype's selectable banks have unique keys. Banks sharing a key would be ordered by the
    // requested spirit, then bank id (spiritTiesNeverDependOnCatalogOrder), never by catalog order.
    let selectable = decoded.banks.filter { !$0.legacy }
    #expect(Set(selectable.map(\.key)).count == selectable.count)
    // Level run on a clear day: the contact-checked rig bank answers; the legacy bank is a size reference.
    // The prototype rig bakes one fixed pose, so the requested Steady spirit is reported as not shown.
    let run = WidgetAnimationAdapter.select(parameters(slope: .flat, posture: .running), environment: .animatable, catalog: decoded)
    guard case .loop(let bank, let substitutions) = run else {
        Issue.record("expected a loop, got \(run)")
        return
    }
    #expect(bank.id == "run-f00-clear")
    #expect(substitutions == [.spirit(requested: .steady, shown: nil)])
}

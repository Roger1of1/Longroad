// Tests for the adapter sketch. Run with Adapter/linux-probe.sh (Linux or macOS); not part of the
// repository's test targets.
import Foundation
import SceneEngine
import Testing

@testable import WidgetAnimationAdapter

private func parameters(
    slope: SlopeTier = .gentle,
    weather: Weather? = .clear,
    body: BodyShape = .level,
    posture: Posture = .walking,
    sketch: SketchFlags = []
) -> SceneParameters {
    SceneParameters(
        slopeTier: slope, position: 0.4, projectedPosition: nil, weather: weather, body: body,
        spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0,
        sketch: sketch, figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )
}

private func bank(_ id: String, _ gait: WidgetAnimationKey.Gait, _ slope: Int, _ sky: WidgetAnimationKey.Sky,
                  bodyTier: Int = 2, cane: Bool = false) -> WidgetAnimationBank {
    let key = WidgetAnimationKey(gait: gait, slopeDegrees: slope, sky: sky, bodyTier: bodyTier, cane: cane)
    return WidgetAnimationBank(id: id, key: key, fontPrefix: "P\(id)", fonts: (0..<30).map { "P\(id)\($0)-Regular" },
                               poster: "\(id)/frame-00.png")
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
    #expect(decoded.banks.allSatisfy { $0.bodyTier == 2 && !$0.cane && $0.fonts.count == 30 })
    // Level run on a clear day: the installed legacy bank answers.
    let run = WidgetAnimationAdapter.select(parameters(slope: .flat, posture: .running), environment: .animatable, catalog: decoded)
    guard case .loop(let bank, let substitutions) = run else {
        Issue.record("expected a loop, got \(run)")
        return
    }
    #expect(bank.id == "run-f00-clear-legacy" && substitutions.isEmpty)
}

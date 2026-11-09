import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// Engines review E5 (8 November 2026): every copy helper of `FeatureRow` carries every stored property it does not set. The
/// helpers are `var copy = self` with only their own fields assigned, so a field added later is carried without being listed; this
/// suite checks that through `Mirror`, so it fails if a helper is ever written field by field again and forgets one. The sample row
/// sets every stored property to a value no default equals, and the first test fails when a new property is added until the sample
/// sets it too. The Codable round trip is checked the same way (decoding is hand-written and lists every field).
@Suite("FeatureRow: every copy helper carries every stored property it does not set")
struct FeatureRowCopyTests {

    /// Every stored property set, none to its default (nil, false, an empty set).
    static let full = FeatureRow(
        cycleID: CycleID("c-1"), cycleStart: Date(timeIntervalSince1970: 1_700_000_000), timezoneOffset: 3_600,
        labels: [.weekend, .training], lnRMSSD: 4.1, sleepRHR: 52, spo2: 96.5, skinTemp: 33.9, isCalibrating: true, isScored: true,
        totalSleepTime: 25_200, remTime: 5_400, slowWaveTime: 4_200, respiratoryRate: 14.2,
        sleepOnset: Date(timeIntervalSince1970: 1_700_000_100), sleepEnd: Date(timeIntervalSince1970: 1_700_025_300), strain: 11.5,
        steps: 8_100, walkingSpeed: 1.3, vo2Max: 44.5, standHours: 10, isWorkday: true, hardwareChanged: true, lnSDNN: 3.9,
        precedingDaytimeZeroStepHR: 61, walkingHeartRate: 95, heartRateRecovery: 25
    )

    /// The value of a stored property as a hashable value, an optional unwrapped; nil for nil (or a type that is not hashable,
    /// which the premise rules out for the sample).
    static func value(_ any: Any) -> AnyHashable? {
        let mirror = Mirror(reflecting: any)
        if mirror.displayStyle == .optional {
            guard let wrapped = mirror.children.first?.value else { return nil }
            return value(wrapped)
        }
        return any as? AnyHashable
    }

    /// Stored property name → value, in declaration order.
    static func fields(_ row: FeatureRow) -> [(name: String, value: AnyHashable?)] {
        Mirror(reflecting: row).children.map { (name: $0.label ?? "?", value: value($0.value)) }
    }

    /// `result` equals `full` in every stored property but those in `changed`, which hold the given values.
    static func expectCarries(_ result: FeatureRow, changed: [String: AnyHashable?], helper: String) {
        let before = fields(full)
        let after = fields(result)
        #expect(after.map(\.name) == before.map(\.name))
        #expect(Set(changed.keys).isSubset(of: before.map(\.name)), "\(helper): unknown fields \(changed.keys.sorted())")
        for (old, new) in zip(before, after) {
            if let expected = changed[old.name] {
                #expect(new.value == expected, "\(helper) sets \(old.name) to \(String(describing: new.value))")
            } else {
                #expect(new.value == old.value, "\(helper) does not carry \(old.name): \(String(describing: old.value)) → \(String(describing: new.value))")
            }
        }
    }

    @Test("Premise: the sample sets every stored property to a non-default value (a new field fails here until it is set)")
    func sampleSetsEveryField() {
        let fields = Self.fields(Self.full)
        #expect(fields.count == 27)
        for field in fields {
            #expect(field.value != nil, "\(field.name) is nil (or not hashable) in the sample")
            if let flag = field.value?.base as? Bool {
                #expect(flag, "\(field.name) is false in the sample")
            }
            if let labels = field.value?.base as? Set<ContextLabel> {
                #expect(!labels.isEmpty)
            }
        }
        #expect(!Self.full.isDetectorEligible, "premise: a calibrating row, so detectorRow copies")
    }

    @Test("adding(labels:), withWorkday, withHardwareChanged, withStrain, withPrecedingDaytimeZeroStepHR, replacingNightReadings")
    func helpers() {
        let full = Self.full
        Self.expectCarries(
            full.adding(labels: [.luteal]), changed: ["labels": AnyHashable(Set<ContextLabel>([.weekend, .training, .luteal]))],
            helper: "adding(labels:)"
        )
        Self.expectCarries(full.adding(labels: []), changed: [:], helper: "adding(labels: [])")
        Self.expectCarries(full.withWorkday(false), changed: ["isWorkday": AnyHashable(false)], helper: "withWorkday")
        Self.expectCarries(full.withWorkday(nil), changed: ["isWorkday": nil], helper: "withWorkday(nil)")
        Self.expectCarries(
            full.withHardwareChanged(false), changed: ["hardwareChanged": AnyHashable(false)], helper: "withHardwareChanged"
        )
        Self.expectCarries(full.withStrain(3.25), changed: ["strain": AnyHashable(3.25)], helper: "withStrain")
        Self.expectCarries(full.withStrain(nil), changed: ["strain": nil], helper: "withStrain(nil)")
        Self.expectCarries(
            full.withPrecedingDaytimeZeroStepHR(70), changed: ["precedingDaytimeZeroStepHR": AnyHashable(70.0)],
            helper: "withPrecedingDaytimeZeroStepHR"
        )
        Self.expectCarries(
            full.replacingNightReadings(sleepRHR: 60, lnRMSSD: nil, lnSDNN: 4.4),
            changed: ["sleepRHR": AnyHashable(60.0), "lnRMSSD": nil, "lnSDNN": AnyHashable(4.4)],
            helper: "replacingNightReadings"
        )
    }

    @Test("detectorRow: a calibration night loses its four morning readings and ln SDNN, nothing else; an eligible row is itself")
    func detectorRow() {
        Self.expectCarries(
            Self.full.detectorRow,
            changed: ["lnRMSSD": nil, "sleepRHR": nil, "spo2": nil, "skinTemp": nil, "lnSDNN": nil],
            helper: "detectorRow"
        )
        var eligible = Self.full
        eligible.isCalibrating = false
        #expect(eligible.isDetectorEligible && eligible.detectorRow == eligible)
    }

    @Test("CY-1's replacingLabels sets the labels only")
    func replacingLabels() {
        Self.expectCarries(
            Self.full.replacingLabels([.luteal]), changed: ["labels": AnyHashable(Set<ContextLabel>([.luteal]))],
            helper: "replacingLabels"
        )
    }

    @Test("effectiveLabels(relabel:): the row's labels, plus the relabel when there is one (E10's one copy of the union)")
    func effectiveLabels() {
        let full = Self.full
        #expect(full.effectiveLabels(relabel: nil) == [.weekend, .training])
        #expect(full.effectiveLabels(relabel: .exogenous) == [.weekend, .training, .exogenous])
        #expect(full.effectiveLabels(relabel: .weekend) == [.weekend, .training])
        #expect(full.adding(labels: [.transientImmune]).labels == full.effectiveLabels(relabel: .transientImmune))
        #expect(EngineRunner.swcOverrides(relabels: [3: .transientImmune], at: 5, verdict: .exogenousSingleNight)
            == [3: .transientImmune, 5: .exogenous])
        #expect(EngineRunner.swcOverrides(relabels: [3: .transientImmune], at: 5, verdict: .none) == [3: .transientImmune])
    }

    @Test("The Codable round trip carries every stored property")
    func codableRoundTrip() throws {
        let decoded = try JSONDecoder().decode(FeatureRow.self, from: JSONEncoder().encode(Self.full))
        Self.expectCarries(decoded, changed: [:], helper: "Codable")
        #expect(decoded == Self.full)
    }
}

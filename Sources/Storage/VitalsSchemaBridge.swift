import Foundation
import os
import SwiftData

extension VitalsSchema {
    /// The bridge from 4.0.0 to 5.0.0 (owner decision 10, research ST-1, 1 November 2026): V4 plus the three `Data` columns that
    /// replace V4's array columns, beside them. **Frozen.** It exists only inside `MigrationPlan`: the app never opens a
    /// container with it as its schema, so no schema marker or backup ever carries 4.1.0.
    ///
    /// Why a bridge and not one custom stage from V4 to V5: SwiftData cannot lightweight-migrate a transformable `[String]`
    /// attribute into a binary one under the same name, and a single custom stage would have to carry the values from V4's
    /// context (`willMigrate`) to V5's (`didMigrate`) outside the store, across the model change, then match them to rows for
    /// which SwiftData documents no identity that survives a model change; a process that died between the two would leave a
    /// 5.0.0 store without its labels. With the bridge, the copy is a write within each row, in one save, and every state the
    /// file can be left in is a whole store from which the plan resumes:
    ///
    /// 1. `V4 → V4_1`, lightweight: adds `contextLabelsPayload`, `meanPayload` and `covariancePayload`, empty. The arrays stay.
    /// 2. `V4_1 → V5`, custom: `willMigrate` (`copyArraysIntoPayloads`) writes each row's arrays into its new columns, in the
    ///    bridge's own context, and saves once; then the lightweight part of the stage drops the three array columns.
    ///
    /// Each lightweight step is Core Data's in-place migration of the SQLite file, which completes or leaves the file as it was.
    /// So a process that dies in step 1 leaves the store at 4.0.0; one that dies after it leaves 4.1.0 with the arrays intact,
    /// and the next open runs step 2 from there; one that dies after step 2's save leaves 4.1.0 with both, and the next open
    /// copies again (the arrays are still the source, so the copy is idempotent) and drops them. `SchemaMigrationV5Tests` opens
    /// a store left in each of these states.
    ///
    /// The six unchanged models are the same classes as in V4 and V5. The two whose layout differs have their own classes here,
    /// under the same simple names, so the entities stay `DailySettlement` and `EngineStateRecord`.
    enum V4_1: VersionedSchema {
        static var versionIdentifier: Schema.Version { .init(4, 1, 0) }
        static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                V4_1.EngineStateRecord.self,
                EventLogEntry.self,
                V4_1.DailySettlement.self,
                JournalTag.self,
                SceneSnapshotRecord.self,
                FocusSessionRecord.self,
                ExperimentUnitRecord.self,
            ]
        }
    }
}

extension VitalsSchema.V4_1 {
    /// Step 2's `willMigrate`: in a context on the bridge schema, writes every row's array columns into the `Data` columns that
    /// replace them (`ArrayColumnCoding`), overwriting whatever they hold (the arrays are the source while they exist), and
    /// saves once. Throws what SwiftData throws; then the stage, and the container's creation, fail, and the store stays at
    /// 4.1.0 with its arrays for the next open.
    static func copyArraysIntoPayloads(in context: ModelContext) throws {
        let settlements = try context.fetch(FetchDescriptor<VitalsSchema.V4_1.DailySettlement>())
        for row in settlements {
            let labels = ArrayColumnCoding.data(fromStrings: row.contextLabels)
            if row.contextLabelsPayload != labels {
                row.contextLabelsPayload = labels
            }
        }
        let states = try context.fetch(FetchDescriptor<VitalsSchema.V4_1.EngineStateRecord>())
        for row in states {
            let mean = ArrayColumnCoding.data(fromDoubles: row.mean)
            if row.meanPayload != mean {
                row.meanPayload = mean
            }
            let covariance = ArrayColumnCoding.data(fromDoubles: row.covariance)
            if row.covariancePayload != covariance {
                row.covariancePayload = covariance
            }
        }
        try context.save()
        Logger(subsystem: "com.longroad.app", category: "store").notice(
            "Store migration to 5.0.0: array columns copied into Data for \(settlements.count, privacy: .public) settlements and \(states.count, privacy: .public) engine-state rows"
        )
    }

    /// The bridge's `DailySettlement`: the 28 columns of 4.0.0 (`VitalsSchema.V3.DailySettlement`), and `contextLabelsPayload`
    /// of 5.0.0 beside `contextLabels`. **Frozen.**
    @Model
    final class DailySettlement {
        var cycleID: String = ""
        var sleepID: String = ""
        var sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)
        var settledAt: Date = Date(timeIntervalSince1970: 0)
        var microlives: Double = 0
        var microlivesLower: Double = 0
        var microlivesUpper: Double = 0
        var baselineAgeLower: Double = 0
        var baselineAgeUpper: Double = 0
        var statusTier: Int = 0
        /// 4.0.0's array column, the source of the copy.
        var contextLabels: [String] = []
        /// 5.0.0's column, filled by `copyArraysIntoPayloads`.
        var contextLabelsPayload: Data = Data()
        var headline: String = ""
        var advice: String = ""
        var dataQuality: String = DataQuality.complete.rawValue
        var isProvisional: Bool = false
        var ageDelta: Double = 0
        var ageDisplayDelta: Int? = nil
        var ageIsCalibrating: Bool = true
        var ageLine: String = "校准中"
        var ageWeekIndex: Int = 0
        var statusAdjustmentYears: Double = 0
        var microlivesSleepComponent: Double = 0
        var microlivesStepsComponent: Double = 0
        var microlivesIsEvaluable: Bool = true
        var ladderPayload: Data = Data()
        var hasSleepRecord: Bool = false
        var watchWornYesterday: Bool = false
        var ageEngineVersion: String = ""

        init(
            cycleID: String = "", sleepID: String = "",
            sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0),
            settledAt: Date = Date(timeIntervalSince1970: 0),
            microlives: Double = 0, microlivesLower: Double = 0, microlivesUpper: Double = 0,
            baselineAgeLower: Double = 0, baselineAgeUpper: Double = 0,
            statusTier: Int = 0, contextLabels: [String] = [], contextLabelsPayload: Data = Data(),
            headline: String = "", advice: String = "",
            dataQuality: String = DataQuality.complete.rawValue,
            isProvisional: Bool = false,
            ageDelta: Double = 0,
            ageDisplayDelta: Int? = nil,
            ageIsCalibrating: Bool = true,
            ageLine: String = "校准中",
            ageWeekIndex: Int = 0,
            statusAdjustmentYears: Double = 0,
            microlivesSleepComponent: Double = 0,
            microlivesStepsComponent: Double = 0,
            microlivesIsEvaluable: Bool = true,
            ladderPayload: Data = Data(),
            hasSleepRecord: Bool = false,
            watchWornYesterday: Bool = false,
            ageEngineVersion: String = ""
        ) {
            self.cycleID = cycleID
            self.sleepID = sleepID
            self.sourceUpdatedAt = sourceUpdatedAt
            self.settledAt = settledAt
            self.microlives = microlives
            self.microlivesLower = microlivesLower
            self.microlivesUpper = microlivesUpper
            self.baselineAgeLower = baselineAgeLower
            self.baselineAgeUpper = baselineAgeUpper
            self.statusTier = statusTier
            self.contextLabels = contextLabels
            self.contextLabelsPayload = contextLabelsPayload
            self.headline = headline
            self.advice = advice
            self.dataQuality = dataQuality
            self.isProvisional = isProvisional
            self.ageDelta = ageDelta
            self.ageDisplayDelta = ageDisplayDelta
            self.ageIsCalibrating = ageIsCalibrating
            self.ageLine = ageLine
            self.ageWeekIndex = ageWeekIndex
            self.statusAdjustmentYears = statusAdjustmentYears
            self.microlivesSleepComponent = microlivesSleepComponent
            self.microlivesStepsComponent = microlivesStepsComponent
            self.microlivesIsEvaluable = microlivesIsEvaluable
            self.ladderPayload = ladderPayload
            self.hasSleepRecord = hasSleepRecord
            self.watchWornYesterday = watchWornYesterday
            self.ageEngineVersion = ageEngineVersion
        }
    }

    /// The bridge's `EngineStateRecord`: the 8 columns of 4.0.0 (`VitalsSchema.V2.EngineStateRecord`), and `meanPayload` and
    /// `covariancePayload` of 5.0.0 beside `mean` and `covariance`. **Frozen.**
    @Model
    final class EngineStateRecord {
        var featureKey: String = ""
        var engineVersion: String = ""
        /// 4.0.0's array columns, the source of the copy.
        var mean: [Double] = []
        var covariance: [Double] = []
        /// 5.0.0's columns, filled by `copyArraysIntoPayloads`.
        var meanPayload: Data = Data()
        var covariancePayload: Data = Data()
        var degreesOfFreedom: Double = 0
        var scale: Double = 0
        var updatedAt: Date = Date(timeIntervalSince1970: 0)
        var payload: Data = Data()

        init(
            featureKey: String = "", engineVersion: String = "",
            mean: [Double] = [], covariance: [Double] = [],
            meanPayload: Data = Data(), covariancePayload: Data = Data(),
            degreesOfFreedom: Double = 0, scale: Double = 0,
            updatedAt: Date = Date(timeIntervalSince1970: 0),
            payload: Data = Data()
        ) {
            self.featureKey = featureKey
            self.engineVersion = engineVersion
            self.mean = mean
            self.covariance = covariance
            self.meanPayload = meanPayload
            self.covariancePayload = covariancePayload
            self.degreesOfFreedom = degreesOfFreedom
            self.scale = scale
            self.updatedAt = updatedAt
            self.payload = payload
        }
    }
}

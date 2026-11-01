import Foundation

/// A long job the person starts by hand in Settings › Your data that keeps running when they leave the app (research BG-2,
/// `docs/research/2026-11-01-backend-and-prediction-research.md`, "Background time is a bonus"; Roger approved it on
/// 1 November 2026, with the system's progress display). The work is the one it always was (`AppEnvironment.importEncryptedBackup`
/// and `exportEncryptedBackup`, `BackupImport`); a `DataJobRun` only asks iOS for the time, shows the progress stage by stage and
/// stops the job at a safe point when the time is gone.
///
/// Progress is per stage. No stage exposes a finer count: the table import is one save, the replay one engine run, the export's
/// read, encryption and write one call each. A bar that moved inside a stage would be a guess, and Apple asks for accurate
/// progress because a person can stop a task that looks stuck. Each stage is worth a ruled share of the bar (`units`), roughly
/// its share of the time on a store of a few years; the finished job's log line gives the real durations (field check 77), from
/// which the shares can be corrected.
public enum DataJob: String, Sendable, CaseIterable {
    /// "Import backup": decrypt, merge the backup into the store and restore its settings, then the cold engine replay.
    case backupImport = "import"
    /// "Export encrypted backup" (all data): read the store and the settings that travel with it, encrypt, write the file.
    case backupExport = "export"

    /// The length of the progress bar in units.
    public static let totalUnits: Int64 = 100

    /// The job's stages, in the order it runs them.
    public var stages: [DataJobStage] {
        switch self {
        case .backupImport: [.decrypt, .importRecords, .replay]
        case .backupExport: [.collect, .encrypt, .save]
        }
    }

    /// The progress shown while the job is in `stage`: the units of the stages before it. A stage of the other job counts as the
    /// first stage.
    public func progress(at stage: DataJobStage) -> DataJobProgress {
        guard let index = stages.firstIndex(of: stage) else {
            return DataJobProgress(stage: stages[0], completedUnits: 0)
        }
        let done = stages[..<index].reduce(Int64(0)) { $0 + $1.units }
        return DataJobProgress(stage: stage, completedUnits: done)
    }

    /// The progress of the finished job: the whole bar, under the last stage's subtitle.
    public var finished: DataJobProgress {
        DataJobProgress(stage: stages[stages.count - 1], completedUnits: Self.totalUnits)
    }

    /// The identifier of one run's continued-processing request: the permitted prefix
    /// (`AppCoreConstants.DataRights.continuedProcessingIdentifierPrefix`, `App/Info.plist` permits it with `*`), the job and a
    /// suffix unique to the run. Unique because a launch handler is registered for exactly this identifier before the request is
    /// submitted, and registering one identifier twice ends the app (`BGTaskScheduler.register` documentation).
    public func continuedProcessingIdentifier(suffix: String) -> String {
        AppCoreConstants.DataRights.continuedProcessingIdentifierPrefix + rawValue + "-" + suffix
    }
}

/// A stage of a data job (`DataJob.stages`). The system shows its subtitle under the job's title (`App/Adapters/DataJobBackgroundAdapter`,
/// String Catalog keys `settings.data.background.*`).
public enum DataJobStage: String, Sendable, CaseIterable {
    /// Import: read the chosen file and decrypt it. Nothing is written yet.
    case decrypt
    /// Import: merge the backup's tables (one save) and write its settings back to the App Group.
    case importRecords
    /// Import: the full engine replay after the import (`ImportReplay`).
    case replay
    /// Export: read the store and the settings that travel with the backup.
    case collect
    /// Export: encrypt (PBKDF2 and AES-GCM).
    case encrypt
    /// Export: write the file, atomically.
    case save

    /// Ruled share of its job's bar (the shares of one job sum to `DataJob.totalUnits`); see `DataJob`.
    public var units: Int64 {
        switch self {
        case .decrypt: 20
        case .importRecords: 45
        case .replay: 35
        case .collect: 45
        case .encrypt: 45
        case .save: 10
        }
    }
}

/// What the system's progress display shows for a data job: the stage (its subtitle) and the units done of `totalUnits`.
public struct DataJobProgress: Sendable, Equatable {
    public let stage: DataJobStage
    public let completedUnits: Int64

    public var totalUnits: Int64 { DataJob.totalUnits }

    public init(stage: DataJobStage, completedUnits: Int64) {
        self.stage = stage
        self.completedUnits = completedUnits
    }
}

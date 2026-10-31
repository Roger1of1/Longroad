import CalibrationTrial
import Foundation
import Storage
import VitalsCore

/// `lr-inspect lp6 <development|final> <manifest.json>`: the LP6 trial analysis (CalibrationTrial; how to run it:
/// docs/plans/2026-10-31-lp6-trial-analysis.md) on copied stores and encrypted exports, which only the Mac can open. A store is read
/// the way the rest of lr-inspect reads it (`InspectStoreLoader`: a temporary copy, the original untouched); an encrypted export is
/// decrypted with the passphrase in the environment variable the manifest names (the passphrase never appears in the manifest or
/// on the command line). Plaintext exports and the synthetic run go through `TrialCommand` itself.
public enum TrialStoreReading {

    public enum Failure: Error, Equatable, CustomStringConvertible {
        case missingPassphrase(studyID: String, variable: String?)

        public var description: String {
            switch self {
            case .missingPassphrase(let studyID, let variable):
                "\(studyID): the encrypted export needs passphraseEnvironment naming a set environment variable"
                    + (variable.map { " (\($0) is not set)" } ?? "")
            }
        }
    }

    /// The loader `TrialCommand.run` calls for stores and encrypted exports. `environment` holds the passphrases.
    public static func loader(environment: [String: String]) -> TrialCommand.Loader {
        { participant, enrolledAt, base in
            if let store = participant.store {
                let dataset = try await InspectStoreLoader.load(storeDirectory: TrialCommand.resolve(store, base: base))
                return Self.participant(dataset, studyID: participant.studyID, enrolledAt: enrolledAt, source: "store \(store)")
            }
            if let file = participant.encryptedExport {
                guard let variable = participant.passphraseEnvironment, let passphrase = environment[variable], !passphrase.isEmpty else {
                    throw Failure.missingPassphrase(studyID: participant.studyID, variable: participant.passphraseEnvironment)
                }
                let envelope = try VitalsExport.decrypt(Data(contentsOf: TrialCommand.resolve(file, base: base)), passphrase: passphrase)
                return Self.participant(envelope, studyID: participant.studyID, enrolledAt: enrolledAt, source: "encrypted export \(file)")
            }
            return nil
        }
    }

    /// One participant from a loaded store: its issued records, check-ins and calibrator runs, the night source in effect at each
    /// issue (the switch timeline, else the latest cycle's source: `aw-` cycles are Apple Watch nights), and the decoding failures.
    static func participant(_ dataset: InspectDataset, studyID: String, enrolledAt: Date, source: String) -> TrialParticipantData {
        let nights = dataset.cycles.map { (start: $0.start, source: NightSourceTimeline.source(of: $0.cycleID)) }
        var payloads = TrialAdapters.Payloads()
        payloads.forecasts = dataset.issuedForecasts
        payloads.checkIns = dataset.feelCheckIns
        payloads.calibratorRuns = dataset.forecastCalibrationRuns
        payloads.decodingFailureTimes = dataset.undecodableTrialEventTimes
        return TrialAdapters.participant(
            studyID: studyID, enrolledAt: enrolledAt, payloads: payloads, source: source,
            nightSource: TrialAdapters.nightSource(timeline: dataset.nightSourceTimeline, nights: nights)
        )
    }

    /// One participant from a decrypted export: the same reading as a store's (`TrialExportReader`: nights are the `cycle`
    /// observations, an `aw-` external id is an Apple Watch night).
    static func participant(_ envelope: ExportEnvelope, studyID: String, enrolledAt: Date, source: String) -> TrialParticipantData {
        TrialExportReader.participant(
            events: envelope.events.map { ($0.kind, $0.detail, $0.recordedAt) },
            observations: envelope.observations.map { ($0.kind, $0.externalID, $0.observedAt) },
            studyID: studyID, enrolledAt: enrolledAt, source: source
        )
    }
}

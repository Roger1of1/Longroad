import Foundation
import VitalsCore

/// Reads the plaintext of an encrypted export (the `ExportEnvelope` JSON that `VitalsExport` encrypts: dates in seconds since 1970,
/// data in base64). Only the event table and the observations' kinds, external ids and times are read; Storage itself is macOS-only,
/// so this is a minimal mirror of the envelope's shape. `lr-inspect lp6` decrypts encrypted exports on the Mac and hands the same
/// plaintext here.
public enum TrialExportReader {

    private struct Envelope: Decodable {
        struct Event: Decodable {
            let recordedAt: Date
            let kind: String
            let detail: Data
        }

        struct Observation: Decodable {
            let kind: String
            let externalID: String
            let observedAt: Date
        }

        let events: [Event]
        let observations: [Observation]
    }

    /// The observation kind that is one night (`ObservationKind.cycle`). Every night is a cycle: a WHOOP cycle, or an Apple Watch
    /// night's synthesized `aw-` cycle (`NightSourceTimeline.source(of: CycleID)`), as the store path reads it
    /// (`TrialStoreReading`). An Apple Watch night is also stored as an `appleNight` observation at the same time, its raw
    /// measurements; that is the same night, not another one, so it is not read.
    public static let nightKind = "cycle"

    public static func participant(plaintext: Data, studyID: String, enrolledAt: Date, source: String) throws -> TrialParticipantData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.dataDecodingStrategy = .base64
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "+inf", negativeInfinity: "-inf", nan: "nan")
        let envelope = try decoder.decode(Envelope.self, from: plaintext)
        return participant(
            events: envelope.events.map { ($0.kind, $0.detail, $0.recordedAt) },
            observations: envelope.observations.map { ($0.kind, $0.externalID, $0.observedAt) },
            studyID: studyID, enrolledAt: enrolledAt, source: source
        )
    }

    /// The same from an envelope's event table and its observations' kinds, external ids and times (an encrypted export decrypted
    /// on the Mac).
    public static func participant(
        events: [(kind: String, detail: Data, recordedAt: Date)], observations: [(kind: String, externalID: String, observedAt: Date)],
        studyID: String, enrolledAt: Date, source: String
    ) -> TrialParticipantData {
        let payloads = TrialAdapters.decode(events: events)
        let nights = observations.filter { $0.kind == nightKind }.map { observation in
            (start: observation.observedAt, source: NightSourceTimeline.source(of: CycleID(observation.externalID)))
        }
        let nightSource = TrialAdapters.nightSource(timeline: NightSourceTimeline(payloads.nightSourceSwitches), nights: nights)
        return TrialAdapters.participant(studyID: studyID, enrolledAt: enrolledAt, payloads: payloads, source: source, nightSource: nightSource)
    }
}

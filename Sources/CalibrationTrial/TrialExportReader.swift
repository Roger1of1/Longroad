import Foundation
import VitalsCore

/// Reads the plaintext of an encrypted export (the `ExportEnvelope` JSON that `VitalsExport` encrypts: dates in seconds since 1970,
/// data in base64). Only the event table and the observations' kinds and times are read; Storage itself is macOS-only, so this is a
/// minimal mirror of the envelope's shape. `lr-inspect lp6` decrypts encrypted exports on the Mac and hands the same plaintext here.
public enum TrialExportReader {

    private struct Envelope: Decodable {
        struct Event: Decodable {
            let kind: String
            let detail: Data
        }

        struct Observation: Decodable {
            let kind: String
            let observedAt: Date
        }

        let events: [Event]
        let observations: [Observation]
    }

    /// The observation kinds that are one night: a WHOOP cycle, an Apple Watch night (`ObservationKind`).
    public static let nightKinds: [String: NightSource] = ["cycle": .whoop, "appleNight": .appleWatch]

    public static func participant(plaintext: Data, studyID: String, enrolledAt: Date, source: String) throws -> TrialParticipantData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.dataDecodingStrategy = .base64
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "+inf", negativeInfinity: "-inf", nan: "nan")
        let envelope = try decoder.decode(Envelope.self, from: plaintext)
        return participant(
            events: envelope.events.map { ($0.kind, $0.detail) }, observations: envelope.observations.map { ($0.kind, $0.observedAt) },
            studyID: studyID, enrolledAt: enrolledAt, source: source
        )
    }

    /// The same from an envelope's event table and its observations' kinds and times (an encrypted export decrypted on the Mac).
    public static func participant(
        events: [(kind: String, detail: Data)], observations: [(kind: String, observedAt: Date)], studyID: String, enrolledAt: Date,
        source: String
    ) -> TrialParticipantData {
        let payloads = TrialAdapters.decode(events: events)
        let nights = observations.compactMap { observation in
            nightKinds[observation.kind].map { (start: observation.observedAt, source: $0) }
        }
        let nightSource = TrialAdapters.nightSource(timeline: NightSourceTimeline(payloads.nightSourceSwitches), nights: nights)
        return TrialAdapters.participant(studyID: studyID, enrolledAt: enrolledAt, payloads: payloads, source: source, nightSource: nightSource)
    }
}

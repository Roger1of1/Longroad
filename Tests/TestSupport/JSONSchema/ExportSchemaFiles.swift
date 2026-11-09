import Foundation

/// The committed export and backup schemas and their samples (`docs/schemas/`, TS-5), read by path from the repository, as
/// the source guards read the repository's files.
public enum ExportSchemaFiles {
    /// The repository root (this file is `Tests/TestSupport/JSONSchema/ExportSchemaFiles.swift`).
    public static let repositoryRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    public static let directory = repositoryRoot.appendingPathComponent("docs/schemas", isDirectory: true)

    /// The plaintext JSON inside an encrypted backup (`ExportEnvelope`).
    public static let backupEnvelope = "backup-envelope.schema.json"
    /// The document inside a wellness export's one event (`WellnessExportFile`).
    public static let wellnessExport = "wellness-export.schema.json"
    /// The JSON inside each raw observation's payload, per kind (TS-5, 3 November 2026).
    public static let observationPayloads = "observation-payloads.schema.json"
    /// The JSON inside the backup's App Group members, per member (TS-5, 3 November 2026).
    public static let appGroupValues = "app-group-values.schema.json"

    /// Committed samples, one per format version the app writes or has written (`docs/schemas/examples/`).
    public enum Sample {
        /// The current writer's envelope (schema 6.0.0, 9 November 2026: the same shape; one event of each kind a day keeps
        /// once the superseded rows are pruned).
        public static let backupSchemaVersion6 = "examples/backup.schemaVersion-6.json"
        /// The schema 5.0.0 writer's envelope (every table and the age columns).
        public static let backupSchemaVersion5 = "examples/backup.schemaVersion-5.json"
        /// The plaintext of `GoldenVectorAppState` (phase 4, 24 September 2026), exactly as the Mac wrote it.
        public static let backupSchemaVersion4 = "examples/backup.schemaVersion-4.json"
        /// The plaintext of `GoldenVector` (phase 1), exactly as the Mac wrote it.
        public static let backupSchemaVersion1 = "examples/backup.schemaVersion-1.json"
        /// A wellness export file, format version 1.
        public static let wellnessFormatVersion1 = "examples/wellness-export.formatVersion-1.json"
    }

    /// The bytes of a file under `docs/schemas/`.
    public static func data(_ name: String) throws -> Data {
        try Data(contentsOf: directory.appendingPathComponent(name))
    }

    /// A schema document, checked by the validator (any keyword it does not implement throws).
    public static func schema(_ name: String) throws -> JSONSchemaDocument {
        try JSONSchemaDocument(data: data(name))
    }
}

/// The JSON settings of the encrypted backup's plaintext, as `Storage.VitalsExport.encrypt` and `decrypt` configure them
/// (dates as seconds since 1970, `Data` as base64, non-finite doubles as the strings "+inf", "-inf" and "nan"; no output
/// formatting, so member order is unspecified).
///
/// Replicated here because `VitalsExport` needs CryptoKit and CommonCrypto, which Linux lacks, while the envelope's Codable
/// types are Foundation only: the schema tests encode with these settings on Linux. `BackupContainerSchemaTests` (Mac) pins
/// them to production: the plaintext inside `VitalsExport.encrypt`'s output is the same JSON value as this encoder's output,
/// and `VitalsExport.decrypt` reads the committed samples.
public enum BackupArchiveJSON {
    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.dataEncodingStrategy = .base64
        encoder.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity: "+inf", negativeInfinity: "-inf", nan: "nan")
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.dataDecodingStrategy = .base64
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "+inf", negativeInfinity: "-inf", nan: "nan")
        return decoder
    }
}

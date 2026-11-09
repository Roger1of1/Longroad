import CryptoKit
import Foundation
import SwiftData
import Testing
import TestSupport
@testable import Storage

/// The encrypted container around the backup envelope, and the production coder against the schema (TS-5). **Mac only**: it
/// needs CryptoKit, CommonCrypto and SwiftData, so tools/linux-check does not compile it (the Linux manifest lists the other
/// files of `Schemas/` by name).
///
/// It ties the Linux tests to production: `VitalsExport.encrypt` writes the same JSON value as `BackupArchiveJSON`'s encoder,
/// `VitalsExport.decrypt` reads every committed sample, the golden vectors' plaintexts are the committed samples byte for byte,
/// the container follows the layout in docs/schemas/README.md, a real store's export validates, and the closed sets that live
/// in SwiftData files are the schema's.
@Suite("Export schemas: the encrypted container and the production coder (Mac)", .serialized)
struct BackupContainerSchemaTests {
    private static let iterations: UInt32 = 1_000
    private static let passphrase = "schema-passphrase"
    /// The header: format version (1 byte), PBKDF2 iterations (4, big-endian), salt (32), nonce (12); then the ciphertext and
    /// the 16-byte tag.
    private static let headerLength = 1 + 4 + 32 + 12
    private static let tagLength = 16

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.backupEnvelope)
    }

    /// The plaintext of a container, opened by the documented layout (not by `VitalsExport.decrypt`, which returns the decoded
    /// envelope): AES-256-GCM with the 49-byte header as additional authenticated data, the key from PBKDF2-HMAC-SHA256 over the
    /// NFC passphrase.
    static func plaintext(of container: Data, passphrase: String) throws -> Data {
        let bytes = [UInt8](container)
        try #require(bytes.count > headerLength + tagLength)
        let iterations = bytes[1..<5].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        let key = try VitalsExport.derivedKey(
            passphrase: passphrase.precomposedStringWithCanonicalMapping, salt: Data(bytes[5..<37]), iterations: iterations
        )
        let tagStart = bytes.count - tagLength
        let box = try AES.GCM.SealedBox(
            nonce: AES.GCM.Nonce(data: Data(bytes[37..<headerLength])), ciphertext: Data(bytes[headerLength..<tagStart]),
            tag: Data(bytes[tagStart...])
        )
        return try AES.GCM.open(box, using: key, authenticating: Data(bytes[0..<headerLength]))
    }

    /// A container around given plaintext bytes, sealed by the documented layout with a fixed salt and nonce: what any writer
    /// that follows docs/schemas/README.md produces.
    static func seal(_ plaintext: Data, passphrase: String) throws -> Data {
        let salt = Data((0..<32).map { UInt8($0) })
        let nonce = Data((0..<12).map { UInt8(200 + $0) })
        var header = Data([VitalsExport.formatVersion])
        header.append(contentsOf: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: iterations >> $0) })
        header.append(salt)
        header.append(nonce)
        let key = try VitalsExport.derivedKey(passphrase: passphrase.precomposedStringWithCanonicalMapping, salt: salt, iterations: iterations)
        let sealed = try AES.GCM.seal(plaintext, using: key, nonce: AES.GCM.Nonce(data: nonce), authenticating: header)
        return header + sealed.ciphertext + sealed.tag
    }

    @Test("VitalsExport.encrypt writes the JSON value the replicated settings write, the schema accepts it, and the container follows the layout")
    func productionEncoderMatchesTheReplica() throws {
        let schema = try Self.schema()
        for (name, envelope) in BackupEnvelopeSamples.all() {
            let container = try VitalsExport.encrypt(envelope, passphrase: Self.passphrase, iterations: Self.iterations)
            let plaintext = try Self.plaintext(of: container, passphrase: Self.passphrase)
            let production = try JSONValue(parsing: plaintext)
            let replica = try JSONValue(parsing: BackupArchiveJSON.encoder().encode(envelope))
            #expect(production.isSchemaEqual(to: replica), "\(name): the archive's JSON settings changed; update BackupArchiveJSON and the schema")
            let failures = try schema.validate(production)
            #expect(failures.isEmpty, "\(name): \(failures)")
            #expect(container.first == 1 && VitalsExport.formatVersion == 1)
            #expect(container[1..<5].elementsEqual([0x00, 0x00, 0x03, 0xE8]), "iterations, big-endian")
            #expect(container.count == Self.headerLength + plaintext.count + Self.tagLength)
            // The replicated decoder reads what production wrote.
            #expect(try BackupArchiveJSON.decoder().decode(ExportEnvelope.self, from: plaintext).settlements.count == envelope.settlements.count)
        }
    }

    @Test("The golden vectors' plaintexts are the committed samples for schema versions 1 and 4, byte for byte")
    func goldenVectorsAreTheCommittedSamples() throws {
        let pairs: [(Data, String, String)] = [
            (GoldenVector.ciphertext, GoldenVector.passphrase, ExportSchemaFiles.Sample.backupSchemaVersion1),
            (GoldenVectorAppState.ciphertext, GoldenVectorAppState.passphrase, ExportSchemaFiles.Sample.backupSchemaVersion4),
        ]
        for (ciphertext, passphrase, file) in pairs {
            #expect(try Self.plaintext(of: ciphertext, passphrase: passphrase) == ExportSchemaFiles.data(file), "\(file)")
        }
    }

    @Test("VitalsExport.decrypt reads every committed sample, sealed by the documented layout, into exactly its envelope")
    func committedSamplesDecodeWithTheProductionDecoder() throws {
        let samples: [(String, ExportEnvelope)] = [
            (ExportSchemaFiles.Sample.backupSchemaVersion1, GoldenVector.envelope()),
            (ExportSchemaFiles.Sample.backupSchemaVersion4, GoldenVectorAppState.envelope()),
            (ExportSchemaFiles.Sample.backupSchemaVersion5, BackupEnvelopeSamples.schemaVersion5Sample()),
            (ExportSchemaFiles.Sample.backupSchemaVersion6, BackupEnvelopeSamples.schemaVersion6Sample()),
        ]
        for (file, expected) in samples {
            let container = try Self.seal(ExportSchemaFiles.data(file), passphrase: Self.passphrase)
            #expect(try VitalsExport.decrypt(container, passphrase: Self.passphrase) == expected, "\(file)")
        }
    }

    @Test("A store's own export, through the production exporter and encrypter, validates")
    func storeExportValidates() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let source = BackupEnvelopeSamples.full(nonFinite: false)
        _ = try await store.importEnvelope(source)
        let exported = try await store.exportEnvelope(appState: source.appState)
        #expect(exported.observations.count == source.observations.count && exported.settlements.count == source.settlements.count)
        #expect(exported.focusSessions.count == source.focusSessions.count && exported.experimentUnits.count == source.experimentUnits.count)
        #expect(exported.settlements.filter { $0.ageColumns != nil }.count == 2)
        let container = try VitalsExport.encrypt(exported, passphrase: Self.passphrase, iterations: Self.iterations)
        let failures = try Self.schema().validate(JSONValue(parsing: Self.plaintext(of: container, passphrase: Self.passphrase)))
        #expect(failures.isEmpty, "\(failures)")
    }

    @Test("The closed sets that live in SwiftData files are the schema's: observation kinds, data quality, the schema major")
    func closedSetsMatchStorage() throws {
        let schema = try Self.schema()
        #expect(ObservationKind.allCases.map(\.rawValue) == BackupEnvelopeSamples.observationKinds)
        #expect(DataQuality.allCases.map(\.rawValue) == BackupEnvelopeSamples.dataQualities)
        let version = try #require(schema.resolve("#/properties/schemaVersion")?.objectValue)
        #expect(version["maximum"]?.numberValue?.value == Double(VitalsSchema.schema.version.major), "a new store major needs a schema update")
    }
}

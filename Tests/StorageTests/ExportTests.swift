import Foundation
import Testing
import VitalsCore
@testable import Storage

/// 串行执行。SwiftData 内存容器并发创建会段错误，见 Task 8 的结论。
@Suite("加密导出", .serialized)
struct ExportTests {

    private func sampleEnvelope() -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: 1,
            engineVersion: VitalsSchema.engineVersion,
            exportedAt: Date(timeIntervalSince1970: 1_757_000_000),
            observations: [
                ExportEnvelope.Observation(
                    kind: "recovery", externalID: "93845",
                    payload: Data(#"{"hrv":61}"#.utf8),
                    observedAt: Date(timeIntervalSince1970: 100),
                    sourceUpdatedAt: Date(timeIntervalSince1970: 100)
                ),
            ],
            settlements: [],
            events: []
        )
    }

    @Test("加密再解密回到原样")
    func roundTrip() throws {
        let envelope = sampleEnvelope()
        let encrypted = try VitalsExport.encrypt(envelope, passphrase: "correct horse")
        let decrypted = try VitalsExport.decrypt(encrypted, passphrase: "correct horse")
        #expect(decrypted == envelope)
    }

    @Test("密文里看不到明文健康数据")
    func ciphertextHidesPlaintext() throws {
        let encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw")
        let asString = String(decoding: encrypted, as: UTF8.self)
        #expect(!asString.contains("93845"))
        #expect(!asString.contains("hrv"))
    }

    @Test("密码错误时抛出，不返回垃圾数据")
    func wrongPassphraseThrows() throws {
        let encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "right")
        #expect(throws: ExportError.wrongPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "wrong")
        }
    }

    @Test("密文被篡改时抛出")
    func tamperedCiphertextThrows() throws {
        var encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw")
        // 翻转末尾一个字节
        let lastIndex = encrypted.index(before: encrypted.endIndex)
        encrypted[lastIndex] ^= 0xFF
        #expect(throws: ExportError.wrongPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "pw")
        }
    }

    @Test("每次加密的盐不同，同一内容产出不同密文")
    func saltIsRandom() throws {
        let envelope = sampleEnvelope()
        let a = try VitalsExport.encrypt(envelope, passphrase: "pw")
        let b = try VitalsExport.encrypt(envelope, passphrase: "pw")
        #expect(a != b)
        // 但都能解开
        #expect(try VitalsExport.decrypt(a, passphrase: "pw") == envelope)
        #expect(try VitalsExport.decrypt(b, passphrase: "pw") == envelope)
    }

    @Test("损坏的短数据抛 corrupted 而不是崩")
    func corruptedDataThrows() throws {
        #expect(throws: ExportError.corrupted) {
            _ = try VitalsExport.decrypt(Data([0x01, 0x02]), passphrase: "pw")
        }
    }

    @Test("从 store 导出包含已落盘的观测与结算")
    func exportFromStore() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        _ = try await store.ingest(
            recovery: RecoveryRecord(
                cycleID: CycleID("1"), sleepID: SleepID("s1"),
                scoreState: .scored, userCalibrating: false,
                restingHeartRate: 52, hrvRMSSD: 61,
                spo2Percentage: 96, skinTempCelsius: 33.2,
                updatedAt: Date(timeIntervalSince1970: 100)
            ),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        try await store.appendEvent(
            cycleID: "1", kind: "settlement", detail: Data(),
            at: Date(timeIntervalSince1970: 300)
        )

        let envelope = try await store.exportEnvelope()
        #expect(envelope.observations.count == 1)
        #expect(envelope.events.count == 1)
        #expect(envelope.schemaVersion == 1)
    }
}

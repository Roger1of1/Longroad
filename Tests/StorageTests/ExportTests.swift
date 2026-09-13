import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行。SwiftData 内存容器并发创建会段错误，见 Task 8 的结论。
@Suite("加密导出", .serialized)
struct ExportTests {

    /// 测试统一用小迭代数，否则每条测试两次 PBKDF2 派生会把测试套跑到数秒。
    /// 生产默认值由 `defaultIterationsMeetsOWASPMinimum` 单独盯住。
    private let testIterations: UInt32 = 1_000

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
                    fetchedAt: Date(timeIntervalSince1970: 150),
                    sourceUpdatedAt: Date(timeIntervalSince1970: 100)
                ),
            ],
            settlements: [
                ExportEnvelope.Settlement(
                    cycleID: "1", sleepID: "s1",
                    sourceUpdatedAt: Date(timeIntervalSince1970: 100),
                    settledAt: Date(timeIntervalSince1970: 200),
                    microlives: 12.5, microlivesLower: 10, microlivesUpper: 15,
                    baselineAgeLower: 30, baselineAgeUpper: 32,
                    statusTier: 2, contextLabels: ["TRAVEL"],
                    headline: "状态良好", advice: "正常训练",
                    dataQuality: "complete", isProvisional: false
                ),
            ],
            events: [],
            journalTags: [
                ExportEnvelope.JournalTag(
                    cycleStart: Date(timeIntervalSince1970: 100),
                    cycleEnd: Date(timeIntervalSince1970: 186_400),
                    question: "Have any alcoholic drinks?",
                    answeredYes: true, notes: "一杯红酒"
                ),
            ]
        )
    }

    @Test("加密再解密回到原样")
    func roundTrip() throws {
        let envelope = sampleEnvelope()
        let encrypted = try VitalsExport.encrypt(envelope, passphrase: "correct horse", iterations: testIterations)
        let decrypted = try VitalsExport.decrypt(encrypted, passphrase: "correct horse")
        #expect(decrypted == envelope)
    }

    @Test("密文里看不到明文健康数据")
    func ciphertextHidesPlaintext() throws {
        let encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: testIterations)
        let asString = String(decoding: encrypted, as: UTF8.self)
        #expect(!asString.contains("93845"))
        #expect(!asString.contains("hrv"))
    }

    @Test("密码错误时抛出，不返回垃圾数据")
    func wrongPassphraseThrows() throws {
        let encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "right", iterations: testIterations)
        #expect(throws: ExportError.wrongPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "wrong")
        }
    }

    @Test("密文被篡改时抛出")
    func tamperedCiphertextThrows() throws {
        var encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: testIterations)
        // 翻转末尾一个字节（落在 tag 里）。
        let lastIndex = encrypted.index(before: encrypted.endIndex)
        encrypted[lastIndex] ^= 0xFF
        #expect(throws: ExportError.wrongPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "pw")
        }
    }

    @Test("文件头（如盐）被篡改时同样抛出——头部整体参与了 AEAD 认证")
    func tamperedHeaderThrows() throws {
        var encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: testIterations)
        // 盐区第一个字节，偏移 5 = 1(version) + 4(iterations)。
        let saltStart = encrypted.index(encrypted.startIndex, offsetBy: 5)
        encrypted[saltStart] ^= 0xFF
        #expect(throws: ExportError.wrongPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "pw")
        }
    }

    @Test("每次加密的盐与 nonce 都不同、都不是全零，且都能解开")
    func saltAndNonceAreRandom() throws {
        let envelope = sampleEnvelope()
        let a = try VitalsExport.encrypt(envelope, passphrase: "pw", iterations: testIterations)
        let b = try VitalsExport.encrypt(envelope, passphrase: "pw", iterations: testIterations)

        // 布局：[1 version][4 iterations][32 salt][12 nonce][ciphertext][16 tag]
        let saltRange = 5..<37
        let nonceRange = 37..<49
        let saltA = Data(a[saltRange])
        let saltB = Data(b[saltRange])
        let nonceA = Data(a[nonceRange])
        let nonceB = Data(b[nonceRange])

        #expect(saltA != saltB)
        #expect(saltA != Data(repeating: 0, count: 32))
        #expect(saltB != Data(repeating: 0, count: 32))
        #expect(nonceA != nonceB)
        #expect(nonceA != Data(repeating: 0, count: 12))
        #expect(nonceB != Data(repeating: 0, count: 12))

        #expect(try VitalsExport.decrypt(a, passphrase: "pw") == envelope)
        #expect(try VitalsExport.decrypt(b, passphrase: "pw") == envelope)
    }

    @Test("损坏的短数据抛 corrupted 而不是崩")
    func corruptedDataThrows() throws {
        #expect(throws: ExportError.corrupted) {
            _ = try VitalsExport.decrypt(Data([0x01, 0x02]), passphrase: "pw")
        }
    }

    @Test("版本号不匹配时抛出 unsupportedVersion，带上实际读到的字节")
    func unsupportedVersionThrows() throws {
        var encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: testIterations)
        encrypted[encrypted.startIndex] = 9
        #expect(throws: ExportError.unsupportedVersion(9)) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "pw")
        }
    }

    @Test("头部迭代数超过上限时判定为损坏，而不是真的去跑那么多轮")
    func excessiveIterationsIsCorrupted() throws {
        var tampered = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: testIterations)
        // 迭代数字段在偏移 1..<5，大端。填成 0xFFFFFFFF，远超上限。
        for offset in 0..<4 {
            tampered[tampered.index(tampered.startIndex, offsetBy: 1 + offset)] = 0xFF
        }
        #expect(throws: ExportError.corrupted) {
            _ = try VitalsExport.decrypt(tampered, passphrase: "pw")
        }
    }

    @Test("iterations 为 0 时加密直接拒绝，不产出用全零密钥加密的文件")
    func zeroIterationsThrowsOnEncrypt() throws {
        #expect(throws: ExportError.invalidIterations) {
            _ = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: 0)
        }
    }

    @Test("头部迭代数为 0 时判定为损坏，不会派生出全零密钥再假装解开")
    func zeroIterationsInHeaderIsCorrupted() throws {
        var encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: testIterations)
        // 迭代数字段在偏移 1..<5，大端。全部填 0。
        for offset in 0..<4 {
            encrypted[encrypted.index(encrypted.startIndex, offsetBy: 1 + offset)] = 0x00
        }
        #expect(throws: ExportError.corrupted) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "pw")
        }
    }

    @Test(
        """
        白盒：直接绕开 encrypt/decrypt 的 iterations>0 校验，验证 derivedKey 自己 \
        不会吞掉 CCKeyDerivationPBKDF 的失败状态、悄悄给出全零密钥
        """
    )
    func derivedKeyRejectsZeroIterationsAtThePrimitiveLevel() throws {
        let salt = Data(repeating: 0xAB, count: 32)
        #expect(throws: ExportError.keyDerivationFailed) {
            _ = try VitalsExport.derivedKey(passphrase: "pw", salt: salt, iterations: 0)
        }
    }

    @Test("传入非零起始索引的 Data 切片也能正常解开")
    func decryptsFromDataSlice() throws {
        let envelope = sampleEnvelope()
        let encrypted = try VitalsExport.encrypt(envelope, passphrase: "pw", iterations: testIterations)
        var padded = Data([0xFF, 0xFF])
        padded.append(encrypted)
        let sliced = padded[2...] // startIndex == 2，不是 0

        let decrypted = try VitalsExport.decrypt(sliced, passphrase: "pw")
        #expect(decrypted == envelope)
    }

    @Test("口令的 NFD 与 NFC 组合形式派生出同一把密钥")
    func passphraseUnicodeNormalization() throws {
        let nfc = "caf\u{00E9}" // é 预组合（NFC）
        let nfd = "cafe\u{0301}" // e + 组合重音符（NFD）
        // Swift 的 String == 按 Unicode 规范等价比较，这两个字符串"相等"；
        // 但 UTF-8 字节不同——不做规范化就会派生出不同的密钥。
        #expect(nfc == nfd)
        #expect(Array(nfc.utf8) != Array(nfd.utf8))

        let envelope = sampleEnvelope()
        let encrypted = try VitalsExport.encrypt(envelope, passphrase: nfd, iterations: testIterations)
        let decrypted = try VitalsExport.decrypt(encrypted, passphrase: nfc)
        #expect(decrypted == envelope)
    }

    @Test("空口令加密时直接拒绝，不产出任何人都能打开的文件")
    func emptyPassphraseThrowsOnEncrypt() throws {
        #expect(throws: ExportError.emptyPassphrase) {
            _ = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "", iterations: testIterations)
        }
    }

    @Test("空口令解密时同样拒绝")
    func emptyPassphraseThrowsOnDecrypt() throws {
        let encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw", iterations: testIterations)
        #expect(throws: ExportError.emptyPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "")
        }
    }

    @Test("生产默认迭代数不能被为了让测试跑快而调低")
    func defaultIterationsMeetsOWASPMinimum() {
        #expect(VitalsExport.defaultIterations >= 600_000)
    }

    @Test("从 store 导出：观测、结算、journal 标签逐字段对应，不发生字段错位")
    func exportFromStoreMapsFieldsCorrectly() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)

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
            cycleID: "1", kind: "settlement", detail: Data(#"{"n":1}"#.utf8),
            at: Date(timeIntervalSince1970: 300)
        )

        try await store.upsertSettlement(DailySettlementSnapshot(
            cycleID: "1", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 400),
            microlives: 12.5, microlivesLower: 10, microlivesUpper: 15,
            baselineAgeLower: 30, baselineAgeUpper: 32,
            statusTier: 2, contextLabels: ["TRAVEL"],
            headline: "状态良好", advice: "正常训练",
            dataQuality: .complete, isProvisional: false
        ))

        // JournalTag 目前没有走 VitalsStore 的写入方法（人工 CSV 导入是后续任务），
        // 直接开一个 ModelContext 写进同一个容器，只为验证 exportEnvelope() 自己的
        // fetch 与字段映射是否正确。
        let journalContext = ModelContext(container)
        journalContext.insert(JournalTag(
            cycleStart: Date(timeIntervalSince1970: 100),
            cycleEnd: Date(timeIntervalSince1970: 186_400),
            question: "Have any alcoholic drinks?",
            answeredYes: true, notes: "一杯红酒"
        ))
        try journalContext.save()

        let envelope = try await store.exportEnvelope()

        #expect(envelope.observations.count == 1)
        let observation = try #require(envelope.observations.first)
        #expect(observation.kind == "recovery")
        #expect(observation.externalID == "1")
        #expect(observation.observedAt == Date(timeIntervalSince1970: 100))
        #expect(observation.fetchedAt == Date(timeIntervalSince1970: 200))
        #expect(observation.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        let decodedRecovery = try JSONDecoder().decode(RecoveryRecord.self, from: observation.payload)
        #expect(decodedRecovery.hrvRMSSD == 61)

        #expect(envelope.events.count == 1)
        let event = try #require(envelope.events.first)
        #expect(event.cycleID == "1")
        #expect(event.kind == "settlement")
        #expect(event.detail == Data(#"{"n":1}"#.utf8))

        #expect(envelope.settlements.count == 1)
        let settlement = try #require(envelope.settlements.first)
        #expect(settlement.cycleID == "1")
        #expect(settlement.sleepID == "s1")
        #expect(settlement.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        #expect(settlement.settledAt == Date(timeIntervalSince1970: 400))
        #expect(settlement.microlives == 12.5)
        #expect(settlement.microlivesLower == 10)
        #expect(settlement.microlivesUpper == 15)
        #expect(settlement.baselineAgeLower == 30)
        #expect(settlement.baselineAgeUpper == 32)
        #expect(settlement.statusTier == 2)
        #expect(settlement.contextLabels == ["TRAVEL"])
        #expect(settlement.headline == "状态良好")
        #expect(settlement.advice == "正常训练")
        #expect(settlement.dataQuality == "complete")
        #expect(settlement.isProvisional == false)

        #expect(envelope.journalTags.count == 1)
        let tag = try #require(envelope.journalTags.first)
        #expect(tag.cycleStart == Date(timeIntervalSince1970: 100))
        #expect(tag.cycleEnd == Date(timeIntervalSince1970: 186_400))
        #expect(tag.question == "Have any alcoholic drinks?")
        #expect(tag.answeredYes == true)
        #expect(tag.notes == "一杯红酒")

        #expect(envelope.schemaVersion == VitalsSchema.V1.versionIdentifier.major)
    }
}

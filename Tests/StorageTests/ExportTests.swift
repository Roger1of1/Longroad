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

    @Test(
        """
        盐字节被篡改时抛出——诚实说明：这条测试证明的是"盐是 PBKDF2 的输入，\
        篡改会派生出不同的密钥、认证必然失败"，跟 AAD 无关（改了盐不管有没有 \
        authenticating: 都会失败）。头部里目前没有一个字节是"只有 AAD 能抓到"的：\
        version 更早被拦下，iterations/salt 都进了 KDF，nonce 本身就是 nonce。\
        AAD 是面向未来的纵深防御（见 encrypt/decrypt 里 authenticating: 那两行的注释），\
        当前没有独立测试证明删掉它会让测试变红
        """
    )
    func tamperedSaltThrowsDueToKeyMismatch() throws {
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

    @Test("data.count 恰好等于 header+tag 长度（密文 0 字节）时判定为损坏")
    func exactMinimumLengthBoundaryIsCorrupted() throws {
        // header(1+4+32+12=49) + tag(16) = 65 字节，密文本身 0 字节。guard 用的是
        // 严格 `>`，恰好相等应该判损坏，不能勉强放过。
        let boundary = Data(repeating: 0, count: 49 + 16)
        #expect(throws: ExportError.corrupted) {
            _ = try VitalsExport.decrypt(boundary, passphrase: "pw")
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

    @Test("iterations 超过上限时加密直接拒绝，不产出一份自己的 decrypt 都打不开的文件")
    func excessiveIterationsThrowsOnEncrypt() throws {
        #expect(throws: ExportError.invalidIterations) {
            _ = try VitalsExport.encrypt(
                sampleEnvelope(), passphrase: "pw", iterations: VitalsExport.maxIterations + 1
            )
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
        白盒：derivedKey 自己也拦得住 0 与超上限的 iterations，不依赖 \
        encrypt/decrypt 的外层校验（诚实说明见下方注释）
        """
    )
    func derivedKeyRejectsIterationsOutOfRangeAtThePrimitiveLevel() throws {
        let salt = Data(repeating: 0xAB, count: 32)
        // 这条验证的是"derivedKey 自己拦住越界的 iterations"（保护阶段 2 若有新
        // 调用点直接调用它），不是"CCKeyDerivationPBKDF 的返回状态没被吞掉"——
        // 后者是修复轮 2 加的白盒测试原本要证明的事，但现在 derivedKey 在真正调用
        // CCKeyDerivationPBKDF 之前就已经用这条 guard 挡住了 iterations = 0，
        // 根本不会走到那次调用。经过探测，`CCKeyDerivationPBKDF` 在当前固定的
        // 调用形状下（密码/盐允许为空都返回成功，派生长度固定 32 不为 0）没有
        // 其它可从这两个参数触发的失败路径，所以状态检查那一行目前没有独立测试
        // 覆盖——这是已知的覆盖空白，代码本身没有被移除，只是诚实记录清楚。
        #expect(throws: ExportError.invalidIterations) {
            _ = try VitalsExport.derivedKey(passphrase: "pw", salt: salt, iterations: 0)
        }
        #expect(throws: ExportError.invalidIterations) {
            _ = try VitalsExport.derivedKey(
                passphrase: "pw", salt: salt, iterations: VitalsExport.maxIterations + 1
            )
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

    @Test("非有限 Double（NaN/±Infinity）不会让整份备份导不出来")
    func nonFiniteDoubleRoundTrips() throws {
        let envelope = sampleEnvelope()
        let withNonFiniteSettlement = ExportEnvelope(
            schemaVersion: envelope.schemaVersion, engineVersion: envelope.engineVersion,
            exportedAt: envelope.exportedAt, observations: envelope.observations,
            settlements: [
                ExportEnvelope.Settlement(
                    cycleID: "nan-case", sleepID: "s-nan",
                    sourceUpdatedAt: Date(timeIntervalSince1970: 0), settledAt: Date(timeIntervalSince1970: 0),
                    microlives: .nan, microlivesLower: -.infinity, microlivesUpper: .infinity,
                    baselineAgeLower: 0, baselineAgeUpper: 0,
                    statusTier: 0, contextLabels: [],
                    headline: "", advice: "", dataQuality: "complete", isProvisional: false
                ),
            ],
            events: envelope.events, journalTags: envelope.journalTags
        )

        // 不能用整体 == 比较：IEEE 754 里 NaN != NaN，逐字段核对非有限值本身。
        let encrypted = try VitalsExport.encrypt(withNonFiniteSettlement, passphrase: "pw", iterations: testIterations)
        let decrypted = try VitalsExport.decrypt(encrypted, passphrase: "pw")
        let settlement = try #require(decrypted.settlements.first)
        #expect(settlement.microlives.isNaN)
        #expect(settlement.microlivesLower == -.infinity)
        #expect(settlement.microlivesUpper == .infinity)
    }

    @Test("生产默认迭代数不能被为了让测试跑快而调低")
    func defaultIterationsMeetsOWASPMinimum() {
        #expect(VitalsExport.defaultIterations >= 600_000)
    }

    @Test(
        """
        从 store 导出：四张表各写至少三行、乱序写入，断言条数、按时间升序的顺序、\
        与逐字段映射——只写一行的话，把 .map 换成只取 .first、或把排序键写错，\
        测试照样会过
        """
    )
    func exportFromStoreMapsFieldsCorrectly() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)

        // 三组标签故意按字母序与时间序相反排列（zulu 最早、alpha 最晚）：
        // 如果谁把排序键写错、改成按字符串排序，导出顺序会变成 alpha/mike/zulu，
        // 跟这里断言的 zulu/mike/alpha 对不上，能被抓到。写入顺序本身也打乱
        // （alpha, zulu, mike），既不是时间序也不是字母序。

        // 观测：三条 recovery，updatedAt 决定 observedAt。
        for (label, updatedAt) in [("alpha", 300.0), ("zulu", 100.0), ("mike", 200.0)] {
            _ = try await store.ingest(
                recovery: RecoveryRecord(
                    cycleID: CycleID("obs-\(label)"), sleepID: SleepID("sleep-obs-\(label)"),
                    scoreState: .scored, userCalibrating: false,
                    restingHeartRate: 52, hrvRMSSD: 61,
                    spo2Percentage: 96, skinTempCelsius: 33.2,
                    updatedAt: Date(timeIntervalSince1970: updatedAt)
                ),
                fetchedAt: Date(timeIntervalSince1970: updatedAt + 50)
            )
        }

        // 事件：三条，recordedAt 决定顺序。
        for (label, recordedAt) in [("alpha", 900.0), ("zulu", 700.0), ("mike", 800.0)] {
            try await store.appendEvent(
                cycleID: "evt-\(label)", kind: "settlement",
                detail: Data("detail-\(label)".utf8), at: Date(timeIntervalSince1970: recordedAt)
            )
        }

        // 结算：三条，不同 cycleID（同一 cycleID 会被 upsert 覆盖成一条），settledAt 决定顺序。
        for (label, settledAt) in [("alpha", 1_200.0), ("zulu", 1_000.0), ("mike", 1_100.0)] {
            try await store.upsertSettlement(DailySettlementSnapshot(
                cycleID: "set-\(label)", sleepID: "sleep-set-\(label)",
                sourceUpdatedAt: Date(timeIntervalSince1970: settledAt - 100),
                settledAt: Date(timeIntervalSince1970: settledAt),
                microlives: 12.5, microlivesLower: 10, microlivesUpper: 15,
                baselineAgeLower: 30, baselineAgeUpper: 32,
                statusTier: 2, contextLabels: ["TRAVEL"],
                headline: "状态-\(label)", advice: "建议-\(label)",
                dataQuality: .complete, isProvisional: false
            ))
        }

        // Journal 标签：三条，cycleStart 决定顺序。JournalTag 目前没有走 VitalsStore
        // 的写入方法（人工 CSV 导入是后续任务），直接开一个 ModelContext 写进同一个
        // 容器，只为验证 exportEnvelope() 自己的 fetch 与字段映射是否正确。
        let journalContext = ModelContext(container)
        for (label, cycleStart) in [("alpha", 1_500.0), ("zulu", 1_300.0), ("mike", 1_400.0)] {
            journalContext.insert(JournalTag(
                cycleStart: Date(timeIntervalSince1970: cycleStart),
                cycleEnd: Date(timeIntervalSince1970: cycleStart + 86_400),
                question: "q-\(label)", answeredYes: false, notes: "notes-\(label)"
            ))
        }
        try journalContext.save()

        let envelope = try await store.exportEnvelope()

        #expect(envelope.observations.count == 3)
        #expect(envelope.observations.map(\.externalID) == ["obs-zulu", "obs-mike", "obs-alpha"])
        let firstObservation = try #require(envelope.observations.first)
        #expect(firstObservation.kind == "recovery")
        #expect(firstObservation.observedAt == Date(timeIntervalSince1970: 100))
        #expect(firstObservation.fetchedAt == Date(timeIntervalSince1970: 150))
        #expect(firstObservation.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        let decodedRecovery = try JSONDecoder().decode(RecoveryRecord.self, from: firstObservation.payload)
        #expect(decodedRecovery.hrvRMSSD == 61)

        #expect(envelope.events.count == 3)
        #expect(envelope.events.map(\.cycleID) == ["evt-zulu", "evt-mike", "evt-alpha"])
        let firstEvent = try #require(envelope.events.first)
        #expect(firstEvent.kind == "settlement")
        #expect(firstEvent.detail == Data("detail-zulu".utf8))

        #expect(envelope.settlements.count == 3)
        #expect(envelope.settlements.map(\.cycleID) == ["set-zulu", "set-mike", "set-alpha"])
        let firstSettlement = try #require(envelope.settlements.first)
        #expect(firstSettlement.sleepID == "sleep-set-zulu")
        #expect(firstSettlement.sourceUpdatedAt == Date(timeIntervalSince1970: 900))
        #expect(firstSettlement.settledAt == Date(timeIntervalSince1970: 1_000))
        #expect(firstSettlement.microlives == 12.5)
        #expect(firstSettlement.microlivesLower == 10)
        #expect(firstSettlement.microlivesUpper == 15)
        #expect(firstSettlement.baselineAgeLower == 30)
        #expect(firstSettlement.baselineAgeUpper == 32)
        #expect(firstSettlement.statusTier == 2)
        #expect(firstSettlement.contextLabels == ["TRAVEL"])
        #expect(firstSettlement.headline == "状态-zulu")
        #expect(firstSettlement.advice == "建议-zulu")
        #expect(firstSettlement.dataQuality == "complete")
        #expect(firstSettlement.isProvisional == false)

        #expect(envelope.journalTags.count == 3)
        #expect(envelope.journalTags.map(\.question) == ["q-zulu", "q-mike", "q-alpha"])
        let firstTag = try #require(envelope.journalTags.first)
        #expect(firstTag.cycleStart == Date(timeIntervalSince1970: 1_300))
        #expect(firstTag.cycleEnd == Date(timeIntervalSince1970: 1_300 + 86_400))
        #expect(firstTag.answeredYes == false)
        #expect(firstTag.notes == "notes-zulu")

        // 字面量而不是拿 VitalsSchema.schema.version.major 自己和自己比——
        // 后者哪怕改回写死的字面量也照样能过，起不到断言作用。
        // R-15-3：导出的 schemaVersion 跟随 VersionedSchema 的 major，V2 起是 2。
        // 换 V3 时这里会先红，逼着一并决定导入门槛（Task 18 拒绝 > 当前 major）。
        #expect(envelope.schemaVersion == 2)
    }

    private func goldenEnvelope() -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: 1,
            engineVersion: "1.0.0",
            exportedAt: Date(timeIntervalSince1970: 1_700_000_000),
            observations: [
                ExportEnvelope.Observation(
                    kind: "recovery", externalID: "golden-1",
                    payload: Data([0x01, 0x02, 0x03]),
                    observedAt: Date(timeIntervalSince1970: 1_000),
                    fetchedAt: Date(timeIntervalSince1970: 2_000),
                    sourceUpdatedAt: Date(timeIntervalSince1970: 1_500)
                ),
            ],
            settlements: [
                ExportEnvelope.Settlement(
                    cycleID: "golden-1", sleepID: "golden-sleep-1",
                    sourceUpdatedAt: Date(timeIntervalSince1970: 1_500),
                    settledAt: Date(timeIntervalSince1970: 3_000),
                    microlives: 10.5, microlivesLower: 9.0, microlivesUpper: 12.0,
                    baselineAgeLower: 29.0, baselineAgeUpper: 31.0,
                    statusTier: 1, contextLabels: ["TRAVEL"],
                    headline: "golden headline", advice: "golden advice",
                    dataQuality: "complete", isProvisional: false
                ),
            ],
            events: [
                ExportEnvelope.Event(
                    recordedAt: Date(timeIntervalSince1970: 3_100),
                    cycleID: "golden-1", kind: "settlement", detail: Data([0x09])
                ),
            ],
            journalTags: [
                ExportEnvelope.JournalTag(
                    cycleStart: Date(timeIntervalSince1970: 1_000),
                    cycleEnd: Date(timeIntervalSince1970: 87_400),
                    question: "Have any alcoholic drinks?",
                    answeredYes: false, notes: "golden notes"
                ),
            ]
        )
    }

    private func data(fromHex hex: String) -> Data {
        var result = Data()
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            if let byte = UInt8(hex[index..<next], radix: 16) {
                result.append(byte)
            }
            index = next
        }
        return result
    }

    @Test(
        """
        黄金向量：硬编码的历史密文必须永远能解回同样的内容。这条测试红了不等于\
        代码写错了——它意味着归档格式变了（日期策略、字段增删、编码方式等），\
        必须先想清楚旧文件怎么办，再决定要不要更新这条向量
        """
    )
    func goldenVectorDecodes() throws {
        // 由 encrypt(goldenEnvelope(), passphrase: "golden-passphrase-v1", iterations: 1_000)
        // 生成一次并固定在这里（salt/nonce 每次加密都随机，但只要生成一次、
        // 把结果原样存下来即可——decrypt 会从数据本身读出 salt/nonce，不需要
        // 它们可复现）。这条测试红了不等于代码写错了，见上方 @Test 的说明。
        let hex = """
            01000003e82a568e56ea1a0610e9e195064476f6b1cbd4d75416f717779d5b062955221df9f5\
            8f6af40b1a7fb28980420dc9c430714db61c62d96c66101986b669d4bdd0e752985ec566eccb\
            45cc777774d2c628f9da47b9ffb9b75f53373fcf9d33512a83260241c69bafdd98fc2b82dba7\
            aac99eedcb88a76025534e8571c1202fc6b51f684b66afc4d87868846c2ab95deb505e52d5ba\
            f92b053f48092c64451504c6bb4a0a661058c25ac1566cab989f2f026594ce18ed392d538394\
            62de0ac84cd34e01d8214600d606b75472fd7bf1f1d8cc6e5f99391d4480b7be34a40b5d471a\
            18958406cebede1acd925a4da96cc28ab95c04269f14676b76085dc0895d65d92d4862b5e523\
            64654a45604dfbc630bc4ea6963f67957fa8731756800ec7494ce6a638d56dbfe0cdc02bb614\
            e2fec5436f54dee6129473684c7d138bc31f2971fc69ca596ac0778224debd0d68fbae407eff\
            74dfe38b7fc2cafa896ebeda43711529fcaff93d5d722b4ff05d11d088a2e575486d5ffda3b7\
            a4207d73e210e10a8df8d9436882c1e2d748b630e40fdb837a070bc260a99a9da598d75e1626\
            d6ec3dfdad923709493080e770ab18ad9b043f544a4cfcad713c1aa8baee00e8575bc76bb5b4\
            3139e09c9307ab8553d08803994904f5451a0545ff91a026e16be34fb9b277241467ebeba16d\
            8232059176ce48e929eee0a5cba0fd71175b0c7f98ed1b5505b8fa1f323daaa8f96aecf85afc\
            b8a83d0304db191f612e132e7d54b5a3bd470d9846427478f98bdc4f048995bb78cc8ec2a265\
            3b73c33e094819406bfd4bd23d92e36709e757703459cdbc69cda41b21f2e62be40f28337e55\
            f877002d91bb2f669fd11084afeeee29efdba33e540060f2093fa9ee11abc3c9f044bcb773ff\
            96b7f94813986ed4c0b71e4c15e259014b3953438f7e4f3cee56d03ad2020909b052bfecf033\
            faa2b4be5d57a7c2bda13dd75a45b2b869e27369ce7b1b3c3242b4a18df71b10ebada586db8e\
            5bb5b9cc46cdf3f676c1eb25d956661005caa9efc97d8509584f96868f088697b489b2535b5a\
            67e4c2ac6ae6d835cfca8faf22e1c21c158f14d589593e8f7d03b556944cdcdebda770131e75\
            e3a2993e96e5117bda2cce682f5986d240b4dcb2a20a19b858a0f95d9e6f393a05086bc8816a\
            6c700ce7e79ea720
            """
        let encrypted = data(fromHex: hex)
        let decrypted = try VitalsExport.decrypt(encrypted, passphrase: "golden-passphrase-v1")
        #expect(decrypted == goldenEnvelope())
    }
}

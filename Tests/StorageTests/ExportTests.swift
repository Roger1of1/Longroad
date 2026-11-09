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
            engineVersion: "1.0.0",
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
        // R-15-3：导出的 schemaVersion 跟随 VersionedSchema 的 major，V5 起是 5，V6 起是 6
        // （1 and 9 November 2026；换下一个版本时这里会先红，逼着一并决定导入门槛。4.0.0 builds' backups, schemaVersion 4, still
        // import: `ImportTests.v4BackupImportsIntoV5`; 5.0.0 builds' too: `ImportTests.v5BackupImportsIntoV6`）。
        #expect(envelope.schemaVersion == 6)

        // 阶段 3 Task 10 与阶段 4 Task 8 新增的表：这份夹具没有写任何场景快照、专注会话或实验单元，
        // 导出应当是空数组，不是缺键或崩溃。
        #expect(envelope.sceneSnapshots.isEmpty)
        #expect(envelope.focusSessions.isEmpty)
        #expect(envelope.experimentUnits.isEmpty)
    }

    @Test("导出的 engineVersion 来自 _snapshot 行：没有快照是空串，有快照就是快照的版本，不是别的引擎状态行的版本")
    func engineVersionComesFromSnapshotRow() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        // 冷启动：没有快照行，R-18-1 规定为空串。
        #expect(try await store.exportEnvelope().engineVersion == "")

        // 放一条 updatedAt 更晚的遗留特征行（V1 布局，版本 1.0.0），再写快照（2.3.0，updatedAt 更早）：
        // 若实现按 updatedAt 取最新一条 EngineStateRecord、而不是按 featureKey 找快照行，会读到 1.0.0。
        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "1.0.0",
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 10, scale: 0.02,
            updatedAt: Date(timeIntervalSince1970: 200)
        ))
        try context.save()
        try await store.saveEngineSnapshot(
            Data([0x01]), engineVersion: "2.3.0", at: Date(timeIntervalSince1970: 100)
        )
        #expect(try await store.exportEnvelope().engineVersion == "2.3.0")
    }

    @Test(
        """
        黄金向量：硬编码的历史密文必须永远能解回同样的内容。这条测试红了不等于\
        代码写错了——它意味着归档格式变了（日期策略、字段增删、编码方式等），\
        必须先想清楚旧文件怎么办，再决定要不要更新这条向量
        """
    )
    func goldenVectorDecodes() throws {
        // 向量本体在 GoldenVector.swift，与 ImportTests.goldenVectorImports 共用同一份。
        let decrypted = try VitalsExport.decrypt(GoldenVector.ciphertext, passphrase: GoldenVector.passphrase)
        #expect(decrypted == GoldenVector.envelope())
    }

    // MARK: - 阶段 4 收口：App Group 段（`ExportEnvelope.AppState`）

    @Test(
        """
        新格式黄金向量（七张表各一行 + App Group 段六项）：硬编码的密文必须永远解回同样的内容。红了意味着归档格式变了，\
        先想清楚旧文件怎么办
        """
    )
    func appStateGoldenVectorDecodes() throws {
        // 向量本体在 GoldenVectorAppState.swift，与 ImportTests.appStateGoldenVectorImports 共用同一份。
        let decrypted = try VitalsExport.decrypt(GoldenVectorAppState.ciphertext, passphrase: GoldenVectorAppState.passphrase)
        #expect(decrypted == GoldenVectorAppState.envelope())
        let appState = try #require(decrypted.appState)
        // 种子大于 2⁶³：十进制字符串逐位无损。
        #expect(appState.engineSeed.flatMap { UInt64($0) } == 18_446_744_073_709_551_557)
        #expect(appState.notificationReadiness == Data(#"["behavior","longTerm"]"#.utf8))
    }

    @Test("旧备份没有 appState 解出 nil；appState 为 nil 的信封编出来不带这个键，与加这一段之前逐键相同；缺项的段解出缺项为 nil")
    func appStateIsOptionalAndBackwardCompatible() throws {
        // 阶段 1 的黄金向量（没有这个键）。
        #expect(try VitalsExport.decrypt(GoldenVector.ciphertext, passphrase: GoldenVector.passphrase).appState == nil)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.dataEncodingStrategy = .base64
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.dataDecodingStrategy = .base64
        let tableKeys: Set<String> = [
            "schemaVersion", "engineVersion", "exportedAt", "observations", "settlements", "events", "journalTags",
            "sceneSnapshots", "focusSessions", "experimentUnits",
        ]
        let withoutState = try #require(try JSONSerialization.jsonObject(with: encoder.encode(sampleEnvelope())) as? [String: Any])
        #expect(Set(withoutState.keys) == tableKeys)

        // 只有种子一项：段里只出这一个键（合成编码对可选属性 encodeIfPresent），解回来其余五项为 nil。
        let base = sampleEnvelope()
        let partial = ExportEnvelope(
            schemaVersion: base.schemaVersion, engineVersion: base.engineVersion, exportedAt: base.exportedAt,
            observations: base.observations, settlements: base.settlements, events: base.events, journalTags: base.journalTags,
            appState: ExportEnvelope.AppState(engineSeed: "7")
        )
        let encoded = try encoder.encode(partial)
        let object = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        #expect(Set(object.keys) == tableKeys.union(["appState"]))
        let section = try #require(object["appState"] as? [String: Any])
        #expect(Set(section.keys) == ["engineSeed"])
        let decoded = try decoder.decode(ExportEnvelope.self, from: encoded)
        #expect(decoded == partial)
        #expect(decoded.appState == ExportEnvelope.AppState(engineSeed: "7", profileSettings: nil))

        // 以后加项：旧 app 解新备份时忽略段里认不出的键。
        var future = object
        var futureSection = section
        futureSection["someFutureKey"] = "x"
        future["appState"] = futureSection
        let fromFuture = try decoder.decode(ExportEnvelope.self, from: JSONSerialization.data(withJSONObject: future))
        #expect(fromFuture.appState == ExportEnvelope.AppState(engineSeed: "7"))

        // 经加密文件往返。
        let file = try VitalsExport.encrypt(partial, passphrase: "pw", iterations: testIterations)
        #expect(try VitalsExport.decrypt(file, passphrase: "pw") == partial)
    }

    @Test("exportEnvelope(appState:) 原样带上调用方给的 App Group 段（Storage 不读 UserDefaults）；不给为 nil")
    func exportEnvelopeCarriesCallerAppState() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        #expect(try await store.exportEnvelope().appState == nil)
        let state = try #require(GoldenVectorAppState.envelope().appState)
        #expect(try await store.exportEnvelope(appState: state).appState == state)
        #expect(try await store.exportEnvelope(appState: ExportEnvelope.AppState()).appState == ExportEnvelope.AppState())
    }

    // MARK: - The settlements' age columns (29 October 2026)

    @Test("Settlement age columns: an old backup's rows (no ageColumns key) decode as nil; a row without them encodes the 15 keys as before; carried columns come back exactly, a nil ageDisplayDelta included")
    func settlementAgeColumnsAreOptionalAndBackwardCompatible() throws {
        // The phase 1 golden vector has no such key.
        let golden = try VitalsExport.decrypt(GoldenVector.ciphertext, passphrase: GoldenVector.passphrase)
        #expect(!golden.settlements.isEmpty)
        #expect(golden.settlements.allSatisfy { $0.ageColumns == nil })

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.dataEncodingStrategy = .base64
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.dataDecodingStrategy = .base64
        let fifteenKeys: Set<String> = [
            "cycleID", "sleepID", "sourceUpdatedAt", "settledAt", "microlives", "microlivesLower", "microlivesUpper",
            "baselineAgeLower", "baselineAgeUpper", "statusTier", "contextLabels", "headline", "advice", "dataQuality",
            "isProvisional",
        ]
        let plain = try #require(sampleEnvelope().settlements.first)
        #expect(plain.ageColumns == nil)
        let plainObject = try #require(try JSONSerialization.jsonObject(with: encoder.encode(plain)) as? [String: Any])
        #expect(Set(plainObject.keys) == fifteenKeys)

        let calibrating = ExportEnvelope.Settlement.AgeColumns(
            ageDelta: -3.2, ageDisplayDelta: nil, ageIsCalibrating: true, ageLine: "校准中", ageWeekIndex: 138,
            statusAdjustmentYears: -0.2, microlivesSleepComponent: 0.8, microlivesStepsComponent: 0.7,
            microlivesIsEvaluable: false, ladderPayload: Data(#"{"stepKnots":[0,4000]}"#.utf8), hasSleepRecord: true,
            watchWornYesterday: false, ageEngineVersion: "3.6.0"
        )
        let carrying = ExportEnvelope.Settlement(
            cycleID: plain.cycleID, sleepID: plain.sleepID, sourceUpdatedAt: plain.sourceUpdatedAt, settledAt: plain.settledAt,
            microlives: plain.microlives, microlivesLower: plain.microlivesLower, microlivesUpper: plain.microlivesUpper,
            baselineAgeLower: plain.baselineAgeLower, baselineAgeUpper: plain.baselineAgeUpper,
            statusTier: plain.statusTier, contextLabels: plain.contextLabels,
            headline: plain.headline, advice: plain.advice, dataQuality: plain.dataQuality, isProvisional: plain.isProvisional,
            ageColumns: calibrating
        )
        let encoded = try encoder.encode(carrying)
        let object = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        #expect(Set(object.keys) == fifteenKeys.union(["ageColumns"]))
        let group = try #require(object["ageColumns"] as? [String: Any])
        #expect(group.count == 12, "ageDisplayDelta nil (calibrating) is an absent key, as for any nil optional")
        #expect(group["ageDisplayDelta"] == nil)
        #expect(try decoder.decode(ExportEnvelope.Settlement.self, from: encoded) == carrying)

        // Through the encrypted file, beside a row without the group.
        let base = sampleEnvelope()
        let mixed = ExportEnvelope(
            schemaVersion: base.schemaVersion, engineVersion: base.engineVersion, exportedAt: base.exportedAt,
            observations: base.observations, settlements: [plain, carrying], events: base.events, journalTags: base.journalTags
        )
        let file = try VitalsExport.encrypt(mixed, passphrase: "pw", iterations: testIterations)
        let decrypted = try VitalsExport.decrypt(file, passphrase: "pw")
        #expect(decrypted == mixed)
        #expect(decrypted.settlements.map(\.ageColumns) == [nil, calibrating])
    }
}

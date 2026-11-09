import CommonCrypto
import CryptoKit
import Foundation
import SwiftData

/// 加密导出。
///
/// 存储文件设了 `isExcludedFromBackup`（见 `VitalsStoreLocation`），所以这是唯一的
/// 备份与换机路径。用 AES-GCM：它同时提供机密性与完整性，密文被改会解密失败而不是
/// 静默返回垃圾。密钥用 PBKDF2-HMAC-SHA256 从口令派生（不是 HKDF —— 见 `derivedKey`）。
///
/// 文件布局（小端记录字段本身的值，但迭代数按大端写，与网络字节序惯例一致）：
///
///     [1 字节 version][4 字节 iterations, 大端 UInt32][32 字节 salt][12 字节 nonce][ciphertext][16 字节 tag]
///
/// `version`/`iterations`/`salt`/`nonce` 这 49 字节头部整体作为 AES-GCM 的 AAD
/// （`authenticating:`）传入，绑定进认证范围——头部任何一个字节被改动，认证都会失败。
public enum VitalsExport: Sendable {
    /// 文件格式版本。
    public static let formatVersion: UInt8 = 1
    /// PBKDF2 生产默认迭代数。OWASP Password Storage Cheat Sheet（2023-10 修订版）对
    /// PBKDF2-HMAC-SHA256 的建议值。测试里除专门断言这个值本身的那一条外，其余全部传
    /// 小得多的迭代数（如 1_000），否则 7 条测试各做两次密钥派生会把测试套跑到 5 秒以上。
    public static let defaultIterations: UInt32 = 600_000
    /// 头部读出的迭代数超过这个数就直接判定 `.corrupted`（很可能是构造出来的恶意文件），
    /// 不实际去跑——PBKDF2 的耗时和迭代数成正比，不设上限的话一个几字节的文件就能让
    /// app 卡死数分钟。
    ///
    /// 访问级别是 internal（不是 `private`）：`derivedKey` 自己也要校验这个上限
    /// （见下方），两处用同一个常量。
    static let maxIterations: UInt32 = 10_000_000

    private static let versionLength = 1
    private static let iterationsLength = 4
    private static let saltLength = 32
    private static let nonceLength = 12
    private static let tagLength = 16
    private static let headerLength = versionLength + iterationsLength + saltLength + nonceLength

    /// 口令强度是调用方的责任：这一层只拒绝空口令（`.emptyPassphrase`），不检查
    /// 长度、字符种类或是否出现在弱口令词典里，也不做任何提示或强制。UI 层如果
    /// 想要求强口令，需要自己校验后再传进来。
    public static func encrypt(
        _ envelope: ExportEnvelope, passphrase: String, iterations: UInt32 = defaultIterations
    ) throws -> Data {
        guard !passphrase.isEmpty else { throw ExportError.emptyPassphrase }
        // 双边校验：0 会让 PBKDF2 派生出全零密钥（见 `derivedKey`）；上限对齐
        // `decrypt` 的 `maxIterations`——否则 `encrypt` 能产出一份自己的 `decrypt`
        // 都打不开的文件（这里的 guard 只是为了抛出更贴切的参数错误，`derivedKey`
        // 自己也会拦，见下方）。
        guard iterations > 0 && iterations <= maxIterations else { throw ExportError.invalidIterations }

        let encoder = JSONEncoder()
        // 归档格式的一部分，两侧必须严格对应，不许改：日期用自 1970 纪元的秒数，
        // 不用 ISO8601（避免日历/时区解析歧义）；Data 用 base64。
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.dataEncodingStrategy = .base64
        // 非有限 Double（.nan/.infinity）钉死成固定字符串，不用 JSONEncoder 默认的
        // .throw：默认策略下，只要 upsertSettlement 曾经写过一个 .nan（它自己不做
        // 有限性校验），此后每一次 encrypt 都会抛 EncodingError，唯一的备份从此
        // 再也导不出来，而故障点离那次坏写入可能隔了几个月。一个坏值让整份备份
        // 导不出来，比把这个坏值原样带过去糟得多——备份必须任何时候都产得出来。
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: "+inf", negativeInfinity: "-inf", nan: "nan"
        )

        let salt = try randomBytes(saltLength)
        let nonceData = try randomBytes(nonceLength)
        let nonce = try AES.GCM.Nonce(data: nonceData)

        let key = try derivedKey(
            passphrase: passphrase.precomposedStringWithCanonicalMapping,
            salt: salt, iterations: iterations
        )
        let header = makeHeader(iterations: iterations, salt: salt, nonce: nonceData)
        // AAD 面向未来的纵深防御：如果以后头部加入不参与 KDF 的字段，篡改它就只能
        // 靠这里的认证挡住。当前头部里的字段（version 在更早的 guard 就被拦下，
        // iterations/salt 都会进 KDF、篡改后派生出不同密钥，nonce 本身就是 nonce）
        // 篡改后都会通过其它机制导致认证失败，所以现在没有一条独立测试能证明
        // "删掉 authenticating: 参数会让测试变红"——这是已知的覆盖空白，不是没做
        // 防护，见 `ExportTests.tamperedSaltThrowsDueToKeyMismatch` 的说明。
        //
        // Memory (D3, 9 November 2026): the plaintext lives only inside this closure, so it is released before the output is
        // built, and the output is allocated once at its final size. Before, the plaintext, the sealed box and an output grown
        // by appending (one more full-size copy when it reallocated) were alive together: about four times the event log.
        let sealed: AES.GCM.SealedBox = try {
            let plaintext = try encoder.encode(envelope)
            return try AES.GCM.seal(plaintext, using: key, nonce: nonce, authenticating: header)
        }()
        let ciphertext = sealed.ciphertext
        var output = Data(capacity: header.count + ciphertext.count + tagLength)
        output.append(header)
        output.append(ciphertext)
        output.append(sealed.tag)
        return output
    }

    /// 同样：口令强度是调用方的责任，这一层只拒绝空口令。
    public static func decrypt(_ data: Data, passphrase: String) throws -> ExportEnvelope {
        guard !passphrase.isEmpty else { throw ExportError.emptyPassphrase }
        // 至少要有头部加 16 字节 tag，且密文本身要有内容。
        guard data.count > headerLength + tagLength else { throw ExportError.corrupted }

        let versionIndex = data.startIndex
        guard data[versionIndex] == formatVersion else {
            throw ExportError.unsupportedVersion(Int(data[versionIndex]))
        }

        let iterationsRange = data.index(data.startIndex, offsetBy: versionLength)
            ..< data.index(data.startIndex, offsetBy: versionLength + iterationsLength)
        let iterations = readBigEndianUInt32(data, range: iterationsRange)
        // 双边校验：恶意构造的大迭代数会让 PBKDF2 卡死；0 会派生出全零密钥
        // （见 `derivedKey`）——构造一份头部迭代数为 0 的文件就能让人拿到一份
        // "正常解开"的备份。文件头此刻还没过 AEAD 认证，这两种坏值都判 `.corrupted`。
        guard iterations > 0 && iterations <= maxIterations else { throw ExportError.corrupted }

        let saltRange = iterationsRange.upperBound
            ..< data.index(iterationsRange.upperBound, offsetBy: saltLength)
        let nonceRange = saltRange.upperBound
            ..< data.index(saltRange.upperBound, offsetBy: nonceLength)
        let bodyRange = nonceRange.upperBound..<data.endIndex
        let tagStart = data.index(data.endIndex, offsetBy: -tagLength)

        let header = Data(data[data.startIndex..<nonceRange.upperBound])
        let salt = Data(data[saltRange])
        let key = try derivedKey(
            passphrase: passphrase.precomposedStringWithCanonicalMapping,
            salt: salt, iterations: iterations
        )

        do {
            let box = try AES.GCM.SealedBox(
                nonce: AES.GCM.Nonce(data: data[nonceRange]),
                ciphertext: data[bodyRange.lowerBound..<tagStart],
                tag: data[tagStart...]
            )
            // 同上：AAD 是纵深防御，当前没有独立测试证明它本身在起作用（见 encrypt
            // 里 authenticating: 那一行的注释）。
            let plaintext = try AES.GCM.open(box, using: key, authenticating: header)

            let decoder = JSONDecoder()
            // 必须和 encrypt 里的 encoder 完全对应，这是归档格式的一部分，不许改。
            decoder.dateDecodingStrategy = .secondsSince1970
            decoder.dataDecodingStrategy = .base64
            decoder.nonConformingFloatDecodingStrategy = .convertFromString(
                positiveInfinity: "+inf", negativeInfinity: "-inf", nan: "nan"
            )
            return try decoder.decode(ExportEnvelope.self, from: plaintext)
        } catch is DecodingError {
            throw ExportError.corrupted
        } catch {
            // AES-GCM 无法区分"密码错"与"头部/密文被篡改"，两者都归为 wrongPassphrase。
            throw ExportError.wrongPassphrase
        }
    }

    private static func makeHeader(iterations: UInt32, salt: Data, nonce: Data) -> Data {
        var header = Data([formatVersion])
        header.append(bigEndianBytes(iterations))
        header.append(salt)
        header.append(nonce)
        return header
    }

    private static func bigEndianBytes(_ value: UInt32) -> Data {
        Data([
            UInt8((value >> 24) & 0xFF), UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF),
        ])
    }

    private static func readBigEndianUInt32(_ data: Data, range: Range<Data.Index>) -> UInt32 {
        data[range].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    }

    /// PBKDF2-HMAC-SHA256 派生密钥。
    ///
    /// 不用 HKDF：RFC 5869 §4 要求输入密钥材料本身高熵，人选口令不是；HKDF 派生一次
    /// 约等于 4 次 SHA-256 压缩，GPU 每秒可试 10^9 量级口令，盐只挡彩虹表、挡不住定向
    /// 爆破。这份文件会躺在 iCloud Drive、AirDrop、邮件附件里，装着多年健康数据。
    ///
    /// 口令先做 Unicode 规范化（NFC）：同一口令在不同系统上输入可能是 NFC 还是 NFD
    /// 组合形式，字节不同会导致派生出不同的密钥，让唯一的备份文件永久打不开——即使
    /// Swift 的 `==` 判断这两个字符串相等。
    ///
    /// 访问级别故意留成 internal（不是 `private`）：这个函数不进公开 API，但
    /// `ExportTests` 需要绕开 `encrypt`/`decrypt` 的外层校验，直接对这个
    /// 函数本身做白盒测试。
    ///
    /// `iterations` 的合法范围（`> 0` 且 `<= maxIterations`）在这里也重新校验一遍，
    /// 不只依赖 `encrypt`/`decrypt` 的外层 guard——模块内直接调它的地方也绕不过这两条边界。
    static func derivedKey(passphrase: String, salt: Data, iterations: UInt32) throws -> SymmetricKey {
        guard iterations > 0 && iterations <= maxIterations else { throw ExportError.invalidIterations }
        let passwordBytes = Array(passphrase.utf8)
        let saltBytes = Array(salt)
        var derived = [UInt8](repeating: 0, count: 32)
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            passwordBytes, passwordBytes.count,
            saltBytes, saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            iterations,
            &derived, derived.count
        )
        // 绝不能丢掉这个状态：失败时 CommonCrypto 不保证碰过 `derived`，它会原样
        // 保持初始化时的全零，被 `SymmetricKey(data:)` 包成一把看起来正常、实际全零
        // 的密钥——静默产出弱密钥，比抛错更危险。
        guard status == kCCSuccess else { throw ExportError.keyDerivationFailed }
        return SymmetricKey(data: derived)
    }

    private static func randomBytes(_ count: Int) throws -> Data {
        var bytes = Data(count: count)
        let status = bytes.withUnsafeMutableBytes { buffer -> Int32 in
            guard let base = buffer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, count, base)
        }
        // 这一刻还没有产出任何文件，不是"文件损坏"，用专门的错误区分开。
        guard status == errSecSuccess else { throw ExportError.randomGenerationFailed }
        return bytes
    }
}

extension VitalsStore {
    /// 把全库导成可加密的载荷。
    ///
    /// `EngineStateRecord`（引擎的派生状态）故意不导出：它设计上就应该能从原始观测
    /// 完整重放出来，引擎版本升级后重放本来就该拿到新结果，不属于"需要备份"的数据。
    ///
    /// `appState`：App Group 里要随备份走的那一段（阶段 4 收口，`ExportEnvelope.AppState`），由调用方读好传进来——
    /// Storage 不读 UserDefaults。生产的调用方只有设置页的「加密导出备份」（AppCore `AppStateBackup.capture` 取值）；
    /// 默认 nil 只给不涉及 App Group 的调用（测试、journal CSV 之类只拼表的信封）。本方法只在用户主动导出时被调用，
    /// 没有任何自动导出（隐私政策承诺）。
    public func exportEnvelope(appState: ExportEnvelope.AppState? = nil) throws -> ExportEnvelope {
        let observations = try modelContext.fetch(
            FetchDescriptor<RawObservationRecord>(sortBy: [SortDescriptor(\.observedAt)])
        ).map {
            ExportEnvelope.Observation(
                kind: $0.kind, externalID: $0.externalID, payload: $0.payload,
                observedAt: $0.observedAt, fetchedAt: $0.fetchedAt,
                sourceUpdatedAt: $0.sourceUpdatedAt
            )
        }
        let settlements = try modelContext.fetch(
            FetchDescriptor<DailySettlement>(sortBy: [SortDescriptor(\.settledAt)])
        ).map { model -> ExportEnvelope.Settlement in
            // All 28 fields. The 13 age and microlife columns go as one group, left out for a row whose columns are all at
            // their defaults (`AgeColumns.unset`; see `ExportEnvelope.Settlement`). `dataQuality` stays the stored string.
            let columns: ExportEnvelope.Settlement.AgeColumns = snapshot(of: model).ageColumns
            return ExportEnvelope.Settlement(
                cycleID: model.cycleID, sleepID: model.sleepID,
                sourceUpdatedAt: model.sourceUpdatedAt, settledAt: model.settledAt,
                microlives: model.microlives, microlivesLower: model.microlivesLower,
                microlivesUpper: model.microlivesUpper,
                baselineAgeLower: model.baselineAgeLower, baselineAgeUpper: model.baselineAgeUpper,
                statusTier: model.statusTier, contextLabels: model.contextLabels,
                headline: model.headline, advice: model.advice,
                dataQuality: model.dataQuality, isProvisional: model.isProvisional,
                ageColumns: columns == .unset ? nil : columns
            )
        }
        let events = try modelContext.fetch(
            FetchDescriptor<EventLogRecord>(sortBy: [SortDescriptor(\.recordedAt)])
        ).map {
            ExportEnvelope.Event(
                recordedAt: $0.recordedAt, cycleID: $0.cycleID,
                kind: $0.kind, detail: $0.detail
            )
        }
        let journalTags = try modelContext.fetch(
            FetchDescriptor<JournalTag>(sortBy: [SortDescriptor(\.cycleStart)])
        ).map {
            ExportEnvelope.JournalTag(
                cycleStart: $0.cycleStart, cycleEnd: $0.cycleEnd,
                question: $0.question, answeredYes: $0.answeredYes, notes: $0.notes
            )
        }
        // 只导最近 keepSceneSnapshots 行：按 generatedAt 降序取前 N 条再翻回升序，
        // 与 `latestSceneSnapshot()`/`trimSceneSnapshots()` 用同一个排序键。
        var sceneSnapshotDescriptor = FetchDescriptor<SceneSnapshotRecord>(
            sortBy: [SortDescriptor(\.generatedAt, order: .reverse)]
        )
        sceneSnapshotDescriptor.fetchLimit = Self.keepSceneSnapshots
        let sceneSnapshots = try modelContext.fetch(sceneSnapshotDescriptor)
            .sorted { $0.generatedAt < $1.generatedAt }
            .map {
                ExportEnvelope.SceneSnapshot(
                    cycleID: $0.cycleID, generatedAt: $0.generatedAt,
                    reason: $0.reason, payload: $0.payload
                )
            }
        let focusSessions = try modelContext.fetch(
            FetchDescriptor<FocusSessionRecord>(sortBy: [SortDescriptor(\.start)])
        ).map {
            ExportEnvelope.FocusSession(
                sessionID: $0.sessionID, kind: $0.kind, start: $0.start,
                end: $0.end, endReason: $0.endReason, statusTier: $0.statusTier,
                readingMinutes: $0.readingMinutes, walkingMinutes: $0.walkingMinutes,
                segmentsPayload: $0.segmentsPayload, costPayload: $0.costPayload,
                selfRating: $0.selfRating, experimentArm: $0.experimentArm,
                hrCoverage: $0.hrCoverage
            )
        }
        let experimentUnits = try modelContext.fetch(
            FetchDescriptor<ExperimentUnitRecord>(sortBy: [SortDescriptor(\.plannedStart), SortDescriptor(\.unitID)])
        ).map {
            ExportEnvelope.ExperimentUnit(
                unitID: $0.unitID, sessionID: $0.sessionID, readingIndex: $0.readingIndex,
                cycleID: $0.cycleID, plannedStart: $0.plannedStart, payload: $0.payload,
                updatedAt: $0.updatedAt
            )
        }
        return ExportEnvelope(
            // R-15-3：跟随当前 VersionedSchema 的 major（V2 → 2，V3 → 3，V4 → 4，V5 → 5，V6 → 6; the payload's JSON shape is
            // the same from 4 to 6: the labels travel as `contextLabels`, a JSON array of strings, as before）。写
            // `schema.version.major` 而不是字面量，换版本时这里自动跟着变、ExportTests 的
            // 字面断言先红，逼着一并决定导入门槛（`importEnvelope` 拒绝 schemaVersion > 当前 major，
            // 用的是同一个表达式）。
            schemaVersion: VitalsSchema.schema.version.major,
            // R-18-1：产出当前派生状态的引擎版本，从 `_snapshot` 行读；没有快照（冷启动）
            // 为空串。只是溯源信息——`importEnvelope` 不读它，
            // 派生状态不进备份，导入后由调用方整段重放。
            engineVersion: try loadEngineSnapshot()?.engineVersion ?? "",
            exportedAt: Date(),
            observations: observations, settlements: settlements, events: events,
            journalTags: journalTags,
            sceneSnapshots: sceneSnapshots, focusSessions: focusSessions,
            experimentUnits: experimentUnits,
            appState: appState
        )
    }
}

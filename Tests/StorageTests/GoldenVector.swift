import Foundation
@testable import Storage

/// 加密导出的黄金向量：一份历史密文，与它必须解回的内容。
///
/// 两条测试共用：`ExportTests.goldenVectorDecodes` 守归档格式（密文永远能解开），
/// `ImportTests.goldenVectorImports` 把导入器接到同一条向量上（承接清单第五节：
/// 「导入器要接到同一条向量上」）。只此一份——复制一份就会有一天两边漂移。
enum GoldenVector {
    static let passphrase = "golden-passphrase-v1"

    /// 由 `VitalsExport.encrypt(envelope(), passphrase: passphrase, iterations: 1_000)` 生成一次并
    /// 固定在这里。salt/nonce 每次加密都随机，但只要生成一次、把结果原样存下来即可——
    /// `decrypt` 从数据本身读出 salt/nonce，不需要它们可复现。
    /// 这条向量红了不等于代码写错了：它意味着归档格式变了（日期策略、字段增删、编码方式等），
    /// 必须先想清楚旧文件怎么办，再决定要不要更新它。
    static let hex = """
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

    static var ciphertext: Data { data(fromHex: hex) }

    /// 密文解开后必须逐字段等于它。`schemaVersion: 1`、`engineVersion: "1.0.0"` 是当年写进去的值：
    /// 前者比现在的 `VitalsSchema.schema.version.major`（2）小，正好验证导入器接受老备份；
    /// 后者只是溯源信息，导入器不读它。
    static func envelope() -> ExportEnvelope {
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

    static func data(fromHex hex: String) -> Data {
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
}

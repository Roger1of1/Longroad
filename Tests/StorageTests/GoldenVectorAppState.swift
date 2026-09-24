import Foundation
@testable import Storage

/// 加密导出的第二条黄金向量（阶段 4 收口「备份覆盖面」）：带 App Group 段（`ExportEnvelope.AppState`）的新格式，
/// 七张表各一行、`appState` 六项全有。与 `GoldenVector`（阶段 1 的四张表格式）并存、互不替代：那一条守「最老的备份永远能解」，
/// 这一条守「当前格式永远能解」——含阶段 3 的场景快照 / 专注会话、阶段 4 的实验单元与 App Group 段，它们原先没有黄金向量。
///
/// 两条测试共用：`ExportTests.appStateGoldenVectorDecodes` 守归档格式，`ImportTests.appStateGoldenVectorImports` 把导入器接到
/// 同一条向量上。只此一份。
///
/// `appState` 里的字节是当时的 app 实际写进 App Group 的 JSON（`ProfileSettings` / `AppPreferences` 的 `.sortedKeys`、
/// `ExperimentCodec` / `CanonicalJSON` 的规范 JSON、层名升序数组），对 Storage 是不透明字节；它们能被 AppCore 解开并写回由
/// `AppStateBackupTests` 守着。种子取大于 2⁶³ 的值，钉住「十进制字符串、不走 JSON 数字」。
enum GoldenVectorAppState {
    static let passphrase = "golden-passphrase-v2"

    /// 由 `VitalsExport.encrypt(envelope(), passphrase: passphrase, iterations: 1_000)` 生成一次并固定在这里（2026-09-24）。
    /// 这条向量红了不等于代码写错了：它意味着归档格式变了，必须先想清楚旧文件怎么办，再决定要不要更新它。
    static let hex = """
        01000003e8a57c193d472ce5328f69044f53d0970b2271523281132b0bcd1a4180212b4ebba4\
        d872cff6fcd390fc0dcccc6cf8d16b057251c859f8241eb081a68995d915fe80344a09aa273c\
        c71b6a39307bdda2ba5d5d0920d51127dbe71846ff26a0e10dbe8107546665c9fa164aae277b\
        550f934d5318eb881e6e76727cff0f69af0421f9fe6075d84de45df023496d658fdf0e44a283\
        c0a2f3322af09adfc1c2b6f15644968366ab6a0e57a7ebb27b0e552fd3146df27577a9a859c7\
        7df3f6054dfa0cf65d5539d3bcd9f323debf84d2806b73f51e5154fa487b68e92cb8bd26ef48\
        0608cca15884a4c0551acbdc817a8b206cc122d97b5eb5ae27bb2136da5e84471cc820ba873a\
        4886cfdac0adab1e946da5b18a03f54b09a72e51600e780f43f3d84b8e13ab998754bc22cf5d\
        3115fdf8346303c4d059d9084876fce97211f7d982e01f6c0c982c6751efa2d94b55c2e9f973\
        fd05dd89fb2f2c2eef5560497603b05f0d18ca72d50f3dcbf48204607bf7832fef2262c3b048\
        33985414611adc8fddfd8227a4e5dbc700de72479c06eb172d25164f42ad59f6fc021175ba85\
        8f80f5bacfb0af00e8f6c909730bb520f6d7dc0db7290b51e9638d74267d6798941d84d19e38\
        213b3af86fc8ab8c7b562ddde510bdb8b93e77791c472f8840280d168954e1067d99ce477c27\
        588c6a85605d2355edf11bf66044a936865c217e067202874906c9f81929ec1c317536d4f3cd\
        5450b74475fef452030f040fb75465532d455d452fb0cd258a5d83ec4d00bdc5018294a2fd41\
        081db7cbf4b5864906b948bf872f9e4ee486c627b3d708a08dcf62aa9cb46c496d737f457933\
        202eb50670b9ab44ccbd71a4bea4005bfeb7553a0824001d403bc15828d1d08b29008a2c44cf\
        4ae94d9b0f8c4185a096793047d32da4ba408e92b51c7f647b4c3077ad2b19921023cf919195\
        b1f2e4a01d94ebc0830d85c3cf3de9ba21722122136f8fbafb7f46d21e28ef76ecd71c2c1571\
        e22f0dd427a3ccb05742874d4dc65a2afc9a466482823d3e3aeffa68dbc2e6bb3c62ef743e34\
        ffdeb30a202632d841901f0a740920f00bf1ba416e9a1fa723596a0959ee0e1a967f720d5bfb\
        58543424ae279d4c9819a2e8fcd28ae1eb6d9aaea25910e34fca4207519170dd8141069886c3\
        a8997e2e4f9f445431747dd0be1d7e4e89bc351ab940ba04f9fecca1c2a870b553587fbdbbe4\
        01b36c7cf6de79e9e0cb1ce07363f12acc7e42f6cf393141875ba1124d98a510c99b532fcf1d\
        5e8c313516d87863c8009d28b8e73a633abe9aaec6beede2abd6fd86478131b40aaab38dfb36\
        d3367e4984c3eb31564f4821df257741c25231e4daa71ecfb835fe97d543706a38c1d2bb5561\
        2b026c3e718fbaec2f517bac440f9364088c5642740fdb0da7d147049c1241cf3d17a801ae24\
        0b349de3cb1d8e4b9c170807f39300eb04d626c08134f05a89536ce5806218d42928dbb08df4\
        1d36d6b46e71ffea8a58f1017f6bdb632ea0673f6d7c310f907c912baf4847f3e84dee77404a\
        ae22308f43d655fb038f06236534402c8a6dd0751f283f5e2c4c1464748cc02245eff6ceeb05\
        5c46362c15e1cfcadb020476e498e7156d40e68502a671e780383464c469c49d29df8dde6939\
        f2b5c3af50fcb4050e2b4d8357ea1af6adeca07e5ad86e2ff981dfe53f14d4c8f3e61d66728d\
        3fd85b74e6eaaa4b33470d6de288a549d52097f1cc864fe2eeaeb5456fe81d940d792d748fe9\
        65e8499e9752e6c6b29d3a9b174fd4d9d4fcf21953b440692ec1b035f44b6acf097dcc900ff2\
        a90758c4431e37571a15960e1277c3a5cd532fb3b34167d17bf9cf2ac6d2902cf2e6639233e9\
        9ee9e401862a6bc14ecdd1df7b5142ee559dbf73ac4bea7641bf41f58df8d16811e78f2be2c5\
        f49fe748e99e0f29723d8be509c3d9f99a53a90d03c9835a79066c8925bb9a831d93b47592c0\
        b96ab4da9e2e058b7e1aaffbbd895fb312f2c5cfb4d4ff78bec6c4ec65a5054fe53625034f8e\
        c02ee8f5f37b75863dc432035ef6c75bc949c15160e46f19105017118d1afb337d8d81c0a5f2\
        654dfccae86512138cf7f4157a54fc9d4042d5bf65c1fd99ad98ca6a7e309fa54ced0c775293\
        2978625459c8845ba1604dd76e73f9c260d9434fb3c1abda34386a2fa4de81ff83dc348c923d\
        02aaac2bb9acc9d0e1ebf3d9da77148f40115ffa232248043e87514d6dd5fe72e1f42b6c0752\
        7e8bd6689a49a231b6b7c958f7e8bd3dfd6eda910a6367467d49701a5aba4498c9d3a2b6ee1a\
        5f7b652a81b52d37b0582c5955fd98e73d61675d699f880c3d3f0de2c83737557e988de0d1b4\
        2dc0d1ced58d4ded719954e741bcbe957dd6300f2a98a5d78e7edfa3c32a71ed55ff7ca7cd1a\
        49029defb1f0cfb998825d4cc693f8d6a086222e41cd7cbdc0dcb44319953b65997d34525503\
        092b269c10be030fc248c4420e539c5daf7e8d04f0983ffca716ae52966ecf215de1cf1c78a9\
        cee7d096b419741033c435fe8e8460e5c5a4ab26bb0f9f7b44e1419c870c2fa916d3b772bd80\
        bb4d0e9c2e21ffc8625b65fb7257982498134dfb914edbdaaa458995a323182bcbfddda491e9\
        b5bab609b529008009f7e8746a4d396f42fb4f6990d943aea3bbfd4f9062cd945d20e4858c8c\
        bfc55a098097b75d7f8886246c4f6ecf4fa3a1bee9043b6d17cd25e840d370b091ae5d0b82ba\
        b8f21a51839e2be4274879b8746d0cd341c548722ac0d146dfee1d72c4e1f44c84592f60ab86\
        9fbf8d0e591093788bd6c3b2a00a575fe9b4b78bd0b2de6e63893e0a67ad718bcfaae1a50821\
        411f58ca542a1602a48c389ef67ab58be54f6f9581228c79e44574d0aebef9e33268a7048f51\
        c31df8cce06c370e329b484c45ba078dc63679d4649fbbf4aded4a4ec80b99ac47a74a8c5f93\
        a3603d75fe873fb583da181a960411f2dd7aee8ad26ad9b6562e04e8dd42f3469a94f9ec9a3a\
        f29cfd3afb495d284698e2f7f182f67eb8275f235ac1b2a793700f4551176df357cf8e615d7c\
        5e4fb5dad7b9b7f1d9ee614a05b4cf1472f68bdb122752d17ba4515a696376a93ddac41801b5\
        2189a3c14c8d6ca436e94fb980249be388dfdbf56d87591edffa6df558faa4745066bc4f8806\
        43b48b35129a46d5dfba52b38cc9f4930be5a2334876001ff70e345b0928742a2edfa815dcc9\
        cfcb9df8e0376f58fb694004e0f881d0092a7abbc16896833f0b2a033945f7ffbae6d14dc5b5\
        1c3b7b447399c726c1f4d36b4bb2e28e783716a290c72d0d919aa2df5eeefcce7189a8cacd11\
        20c10ff2c972e4e973380b7e2f5c8e0860e0301181b2c1df85c356f3b1ecf9b744da18e3eabd\
        10f3be228320607923ba68b87b23053ae6478f0e70e13b0eb47658da0786a4bd4671fbe28f90\
        6bdc108f1b99e26982adf3650cae1ea4b7db7a42e3a2ec0cb85a9bc67ede290fb1c12eef8b0c\
        16972e11e04a83317a030333370dc86cffbf9fa7329c49df138c6edcb50aba1d3e9fab621f35\
        77b178521194e6cf90bb0ed608673a3faf823e31ad224bd812a92db27944ac1a7898f315c5aa\
        90e876c2cfee6e7a0879a07fc5f3d7dd7bd27eb233c97b56d8fd0d2f6df9c2e9621415bf4b84\
        789fdcac9c1ee246577afea2582f3af03954e1e63b623ae1dccd91bb979d313f6bd784447c31\
        9ba33df6ad2c62842fff556a86b0e7541565ae8adc4338bb6f3f82a68e56227c058f3bb595ea\
        41e99a7f7aa52bf00ff453a699871c51f47cf60d09aee8d5f64b8300a0b9aa3f1fd0ad18bc38\
        bd6fe16d3969241ab0c79c0ae6fc78742fede8926d1c3331232e331409a5359655608dd0f135\
        987282c88433839d306aec58e10191e05aff2f0943ae09b9e5fe34a484921c56a43bc188e81d\
        d4eab1fc857c39e591696ebf1ebd4a2d45629793cb3be9b0f97d7625815b91ab8d35167bc07b\
        6d53a184e9bd367313a82cd5163ea41f5db42b486538cc3f783c8d5f81f5a258686498192130\
        6d44b2b055cb64871499db32500d368f451ea4879d85fe7c793308ee125346b918540d0dbea1\
        d0a208c73defa7ecd29a9ac0f83f3131340b59a1b9bc3f1c
        """

    static var ciphertext: Data { GoldenVector.data(fromHex: hex) }

    /// 密文解开后必须逐字段等于它。`schemaVersion: 4`、`engineVersion: "2.8.0"` 是生成时的值（只是溯源信息）。
    static func envelope() -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: 4,
            engineVersion: "2.8.0",
            exportedAt: Date(timeIntervalSince1970: 1_790_000_000),
            observations: [
                ExportEnvelope.Observation(
                    kind: "cycle", externalID: "golden-v2-1",
                    payload: Data(#"{"id":"golden-v2-1"}"#.utf8),
                    observedAt: Date(timeIntervalSince1970: 1_780_000_000),
                    fetchedAt: Date(timeIntervalSince1970: 1_780_090_000),
                    sourceUpdatedAt: Date(timeIntervalSince1970: 1_780_080_000)
                ),
            ],
            settlements: [
                ExportEnvelope.Settlement(
                    cycleID: "golden-v2-1", sleepID: "golden-v2-sleep-1",
                    sourceUpdatedAt: Date(timeIntervalSince1970: 1_780_080_000),
                    settledAt: Date(timeIntervalSince1970: 1_780_090_000),
                    microlives: -1.25, microlivesLower: -2.5, microlivesUpper: 0.5,
                    baselineAgeLower: 33.0, baselineAgeUpper: 36.0,
                    statusTier: 2, contextLabels: ["WEEKEND", "LUTEAL"],
                    headline: "golden-v2 headline", advice: "golden-v2 advice",
                    dataQuality: "partial", isProvisional: true
                ),
            ],
            events: [
                ExportEnvelope.Event(
                    recordedAt: Date(timeIntervalSince1970: 1_780_090_001),
                    cycleID: "golden-v2-1", kind: "experimentLifecycle", detail: Data(#"{"modes":{}}"#.utf8)
                ),
            ],
            journalTags: [
                ExportEnvelope.JournalTag(
                    cycleStart: Date(timeIntervalSince1970: 1_780_000_000),
                    cycleEnd: Date(timeIntervalSince1970: 1_780_086_400),
                    question: "Have any alcoholic drinks?",
                    answeredYes: true, notes: "golden-v2 notes"
                ),
            ],
            sceneSnapshots: [
                ExportEnvelope.SceneSnapshot(
                    cycleID: "golden-v2-1", generatedAt: Date(timeIntervalSince1970: 1_780_090_100),
                    reason: "settlement", payload: Data([0xDE, 0xAD, 0xBE, 0xEF])
                ),
            ],
            focusSessions: [
                ExportEnvelope.FocusSession(
                    sessionID: "golden-v2-session", kind: "reading",
                    start: Date(timeIntervalSince1970: 1_780_100_000), end: Date(timeIntervalSince1970: 1_780_103_600),
                    endReason: "user", statusTier: 1, readingMinutes: 50, walkingMinutes: 10,
                    segmentsPayload: Data("[]".utf8), costPayload: Data("{}".utf8),
                    selfRating: 4, experimentArm: "walkLength=high", hrCoverage: 0.875
                ),
            ],
            experimentUnits: [
                ExportEnvelope.ExperimentUnit(
                    unitID: "golden-v2-session#0", sessionID: "golden-v2-session", readingIndex: 0, cycleID: "golden-v2-1",
                    plannedStart: Date(timeIntervalSince1970: 1_780_100_000), payload: Data("unit".utf8),
                    updatedAt: Date(timeIntervalSince1970: 1_780_103_700)
                ),
            ],
            appState: ExportEnvelope.AppState(
                engineSeed: "18446744073709551557",
                profileSettings: Data(
                    #"{"isRegularlyTrained":true,"lifeTableRegion":"JP","sleepRHRReferenceOverride":52,"vo2MaxCalibration":48.5,"vo2MaxCalibrationOffset":2.25,"whoopHardwareChanges":[788932800]}"#
                        .utf8
                ),
                preferences: Data(
                    #"{"defersAcuteAlertsToWhoop":true,"experimentEnabled":false,"hidesAgeLine":true,"notificationChoice":"requested","onboardingCompleted":true,"rhythmOverrides":{"go":{"readingMinutes":40,"walkingMinutes":6}},"selfRatingEnabled":false}"#
                        .utf8
                ),
                experimentLifecycle: Data(
                    #"{"concludedAt":{"walkLength":1765000000},"lastAnalyzedWeek":2900,"modes":{"walkLength":"fixedHigh"},"startedAt":1760000000,"streak":{"readingInterval":-2},"votedThrough":{"readingInterval":1766000000}}"#
                        .utf8
                ),
                forecastCalibration: Data(
                    #"{"lastRunAt":1766500000,"parameters":{"a12":0.08,"a24":0.18,"e0":0.2,"forecastWindow":10800,"hysteresis":0.02,"phi12OffsetHours":9.5,"sunnyMinimumWindow":5400,"tauDecayHours":4.2,"tauEMinutes":90,"tauRiseHours":18.2,"tauWHours":0.5,"theta":0.38,"w0":0.1}}"#
                        .utf8
                ),
                notificationReadiness: Data(#"["behavior","longTerm"]"#.utf8)
            )
        )
    }
}

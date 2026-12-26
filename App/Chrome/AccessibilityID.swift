/// 界面元素的无障碍标识符（阶段 6 第 8 节）：XCUITest 只按它定位，不按文字——双语与伪语言都能跑。
///
/// 纯常量、只依赖标准库：UI 测试 target 也编这个文件（`project.yml` 的 `LongroadUITests` 源码列着它）。要加新的就在对应的命名空间里
/// 追加一行；已有的不改名（UI 测试按值定位）。标识符的值不进目录、不给人看。
enum AccessibilityID {

    enum Root {
        static let launching = "root.launching"
        /// DEBUG's count of what the system was asked for (`-DVRequestMark YES`), for the UI tests alone.
        static let requests = "root.requests"
        static let startupFailed = "root.startupFailed"
        static let startupRetry = "root.startupRetry"
    }

    enum Onboarding {
        static let appleWatchExplainer = "onboarding.appleWatchExplainer"
        static let backButton = "onboarding.backButton"
        static let connectButton = "onboarding.connectButton"
        static let credentialClientID = "onboarding.credentialClientID"
        static let credentialSecret = "onboarding.credentialSecret"
        static let editCredentialsButton = "onboarding.editCredentialsButton"
        /// "See an example" on the night-data page (Apple Watch path, in the footer), which opens `Example.screen`.
        static let exampleLink = "onboarding.exampleLink"
        static let healthAccess = "onboarding.healthAccess"
        static let healthAllowButton = "onboarding.healthAllowButton"
        static let notNowButton = "onboarding.notNowButton"
        static let oneTapButton = "onboarding.oneTapButton"
        static let primaryButton = "onboarding.primaryButton"
        static let progressDots = "onboarding.progressDots"
        static let screen = "onboarding.screen"
        static let tourExample = "onboarding.tourExample"
        static let useAppleWatchButton = "onboarding.useAppleWatchButton"
        static let useWhoopButton = "onboarding.useWhoopButton"
        /// The Apple Health page's one button before Apple's own sheet, and its folded list of what is read (D-UI-25).
        static let healthContinue = "onboarding.healthContinue"
        static let healthReadsRow = "onboarding.healthReadsRow"
        static let whoopConnect = "onboarding.whoopConnect"

        /// 每一步的容器（`OnboardingStep` 的 rawValue：tour、whoop、health、profile、whoopWrites、notifications、trial、finale）。
        /// Since 23 October 2026 `profile` is the "About you" section inside the `health` page (no page of its own).
        static func step(_ rawValue: String) -> String { "onboarding.step." + rawValue }
        /// 价值说明那一串小格（`TourPage`：slope、weather）。Three pages until 23 October 2026, then three rows of the one tour page,
        /// two since U-10 (21 November 2026; `focus` is gone), inside `step("tour")`.
        static func tourPage(_ name: String) -> String { "onboarding.tourPage." + name }
        /// The last page's road card by the first day's outlook (UI plan lane 3, `FirstPictureOutlook`): `checking`, `noHistory`,
        /// `today` (a history with last night on record and scored), `incomplete` (last night there but not scored) or `tomorrow`
        /// (a history without last night).
        static func finaleForm(_ name: String) -> String { "onboarding.finaleForm." + name }
    }

    enum Paywall {
        /// 付费墙弹层的关闭键（Field Notebook：页眉右上的 X）。
        static let closeButton = "paywall.closeButton"
        static let includedList = "paywall.includedList"
        static let price = "paywall.price"
        static let purchaseSection = "paywall.purchaseSection"
        static let restoreButton = "paywall.restoreButton"
        static let retryButton = "paywall.retryButton"
        static let sheet = "paywall.sheet"
        static let terms = "paywall.terms"
        static let trialButton = "paywall.trialButton"
        static let unlockButton = "paywall.unlockButton"
    }

    enum Locked {
        static let includedButton = "locked.includedButton"
        static let overlay = "locked.overlay"
        static let primaryButton = "locked.primaryButton"
        static let restoreButton = "locked.restoreButton"
        static let settingsButton = "locked.settingsButton"
    }

    enum Scene {
        static let bottomLinks = "scene.bottomLinks"
        static let canvas = "scene.canvas"
        static let checkInLink = "scene.checkInLink"
        static let chromeLine = "scene.chromeLine"
        static let landingCard = "scene.landingCard"
        /// "How do you feel?" under an acute landing card (decision 12, F14), which opens the check-in as Home's footer link does.
        static let landingCheckIn = "scene.landingCheckIn"
        static let landingDismiss = "scene.landingDismiss"
        static let landingNotRelevant = "scene.landingNotRelevant"
        static let landingUseful = "scene.landingUseful"
        static let settingsButton = "scene.settingsButton"
        /// Home's header button that opens the Notebook hub.
        static let notebookButton = "scene.notebookButton"
        /// The Notebook's handle on the scene Home's sand (`SceneNotebookHandleView`, 21 November 2026): hidden from VoiceOver (the
        /// header's button is the control it meets), so the UI tests find it by DEBUG's mark of its place (`handleMark`), not by
        /// this identifier.
        static let notebookHandle = "scene.notebookHandle"
        static let setupPrompt = "scene.setupPrompt"
        static let trialEndingSoon = "scene.trialEndingSoon"
        /// 首页唯一的专注按钮空闲时（「Start focus」；会话中同一颗按钮换成 `Focus.endButton`，A1）。
        static let startFocusButton = "scene.startFocusButton"
        /// The classic Home's summary line under the verdict (D-UI-14: slope, sky and today's road in words), there once the
        /// readouts are read. The scene Home has no line under its verdict since 28 November 2026 (Roger, the UI text audit's
        /// L1): its tests wait for the day's verdict instead (`dayVerdict`).
        static let summary = "scene.summary"
        /// The scene Home's verdict when it is the settled day's own sentence (`SceneChromeState.subtitle` with a settled picture), or
        /// on a day without one what the person in the picture, the sky or the hill says (`SceneAnswer.speaker`, 25 December 2026):
        /// there only once a settled picture is in, never on the first run, a notice, a setup prompt or the trial's last day (its
        /// container is `chromeLine` in every state). What the scene Home's UI tests and screenshot stops wait for since its notes
        /// went (1 December 2026, D-UI-23; until then the Recovery note, there once the readouts were read).
        static let dayVerdict = "scene.dayVerdict"
        /// Home's "Notes" toggle (D-UI-14), which unfolds the readout entries in place.
        static let notesToggle = "scene.notesToggle"
        /// "See an example" on Home until the first settled picture: on the verdict card, or under the lock card
        /// (`ExampleEntry.offersOnHome`).
        static let exampleLink = "scene.exampleLink"

        /// 首页的读数条目（`scene.entry.slope`、`.weather`、`.bodyAge`、`.road`；后缀是 `HomeLayout.Entry` 的 rawValue）, in the
        /// Notes section since D-UI-14 (open it first: `notesToggle`).
        static func entry(_ rawValue: String) -> String { "scene.entry." + rawValue }
        /// The parts of the scene Home's picture that open their pages at a touch (D-UI-29): the sky's piece, the figure, and the hill under
        /// the road's line. One layer hears all three (`SceneTouchLayer`) and is hidden from VoiceOver, which has the picture's actions for
        /// the same pages; the UI tests find them by DEBUG's marks of their places (`-DVSceneMarks YES`).
        static let skyPiece = "scene.skyPiece"
        static let figure = "scene.figure"
        static let hill = "scene.hill"
        /// "Tap the road, the sky or the person", under the grabber until the picture has been touched once (`SceneTouchCaption`).
        static let touchCaption = "scene.touchCaption"
        /// The scene Home's text column (the date, a landing card, the verdict) in a scroll view that ends above the figure, where on
        /// the picture it would come down onto it (a large text size; `SceneTextColumn`). Until 1 December 2026 it was the notes'
        /// list, `scene.notesList` (outside review A-1); the notes left the scene Home that day (D-UI-23).
        static let textScroll = "scene.textScroll"
        /// DEBUG's marks for the scene Home's UI tests (`-DVSceneMarks YES`; nothing to see or touch): where the figure's frames
        /// reach, one element per zone, `scene.figureReach.0` the highest; the picture's three parts (above), each once a touch on it opens
        /// something; and where the Notebook's handle takes its touches (`handleMark`), which the handle itself, hidden from VoiceOver,
        /// cannot tell a test.
        static func figureReach(_ index: Int) -> String { figureReachPrefix + String(index) }
        static let figureReachPrefix = "scene.figureReach."
        static let handleMark = "scene.handleMark"
    }

    /// "See an example" (31 October 2026): Home on sample data, over the onboarding page or the Home it was opened from. Inside
    /// it Home's own identifiers apply (`Scene.summary`, `Scene.notesToggle`, `Scene.entry(_:)`, the `Detail` sheet): look them
    /// up under `screen`.
    enum Example {
        /// The example's page (a container).
        static let screen = "example.screen"
        /// The "Example" mark in the header's margin.
        static let marker = "example.marker"
        /// The way out: "Back to my data" from Home, "Close example" from onboarding.
        static let close = "example.close"
        /// The switch between the calm day and the steep, rainy one.
        static let dayToggle = "example.dayToggle"
        /// The actions strip at the foot of the page (a container).
        static let actions = "example.actions"
    }

    /// The sample day on the scene Home (D-UI-25): the first screen after install, Home until the person's own first picture, and
    /// "How it works" in Settings. Home's own identifiers (`Scene`) apply inside it.
    enum Sample {
        /// The sample Home (a container), and the "Sample day" stamp where the date stands: on its page, and at the head of its Details.
        static let screen = "sample.screen"
        static let stamp = "sample.stamp"
        static let detailsStamp = "sample.detailsStamp"
        /// The quieter line under the sample's headline.
        static let line = "sample.line"
        /// One of the three days to try in "How it works", by its name: `rested`, `usual`, `wornOut`.
        static func choice(_ day: String) -> String { "sample.choice." + day }
        static let useMyData = "sample.useMyData"
        static let lookAround = "sample.lookAround"
        /// The sentence that says how far the person's own first picture is, and "What do I need?" under it.
        static let status = "sample.status"
        static let needs = "sample.needs"
        /// "Check Health access", the one button on "What do I need?".
        static let checkHealth = "sample.checkHealth"
        /// "Close", where the sample was opened from Settings.
        static let close = "sample.close"
    }

    /// The Notebook hub: a sheet over Home with every reading in one anatomy, and the week's ledger.
    enum Notebook {
        static let sheet = "notebook.sheet"
        static let close = "notebook.close"
        /// Opened from the scene Home (D-UI-30): Settings beside the close button, the day in one sentence, and "Focus timer" at Today's end.
        static let settings = "notebook.settingsButton"
        static let headline = "notebook.headline"
        static let focusTimer = "notebook.focusTimer"
        /// The two tabs; `tab("today")` is "notebook.tab.today".
        static func tab(_ raw: String) -> String { "notebook.tab.\(raw)" }
        /// A reading's card on the Today tab, by its entry's raw value.
        static func card(_ raw: String) -> String { "notebook.card.\(raw)" }
        /// The week's ledger, and one of its rows: `figure`, `recovery`, `sleep`, `road`.
        static let week = "notebook.week"
        static func weekRow(_ raw: String) -> String { "notebook.week.\(raw)" }
        /// "Put the picture on your Home Screen" at the foot of the Today tab, the steps it unfolds and its close mark (D-UI-25).
        static let widgetCard = "notebook.widgetCard"
        static let widgetSteps = "notebook.widgetSteps"
        static let widgetCardClose = "notebook.widgetCardClose"
    }

    /// 首页读数的详情页（Field Notebook 第 2 步，计划第 4 节）：一个弹层，四页按条目换。
    enum Detail {
        static let sheet = "detail.sheet"
        static let close = "detail.close"
        /// What a page says first (`PageHead`, D-UI-28): the answer, and the blue box with what to do today.
        static let headline = "detail.headline"
        static let advice = "detail.advice"
        /// "How do you feel?" on the Energy page, while it has nothing but an answer to go by.
        static let checkIn = "detail.checkIn"
        /// "See the numbers", the closed row every page ends with (`NumbersFold`).
        static let numbers = "detail.numbers"
        /// The body-age page's number (D-UI-25): there in the first frame; the sign that the page has loaded.
        static let bodyAgeValue = "detail.bodyAgeValue"

        /// 一页（`detail.slope`、`.weather`、`.bodyAge`、`.road`；后缀是 `HomeLayout.Entry` 的 rawValue）。
        static func page(_ rawValue: String) -> String { "detail." + rawValue }
        /// The seven nights of You today, and one of them (`detail.figureAgeDay.<n>`, 0 the oldest, 6 today).
        static let figureAgeWeek = "detail.figureAgeWeek"
        static func figureAgeDay(_ index: Int) -> String { "detail.figureAgeDay." + String(index) }
        /// The line under them: the picture's rule, or what the touched night was (D-UI-28).
        static let figureAgeLine = "detail.figureAgeLine"
        /// The line in Details' week that says why the touched day looked as it did (D-UI-25).
        static let figureAgeDayReason = "detail.figureAgeDayReason"
        /// The Recovery chart's range choice (7 / 28 / 90 nights): the group, and one choice (`detail.slopeRange.<nights>`).
        static let slopeRangeGroup = "detail.slopeRange"
        static func slopeRange(_ nights: Int) -> String { "detail.slopeRange." + String(nights) }
    }

    /// 「我的感觉」（2026-10-08）。
    enum CheckIn {
        static let sheet = "checkIn.sheet"
        /// The scene Home's quick note: a face keeps it (D-UI-30).
        static let quickNote = "checkIn.quickNote"
        static let close = "checkIn.close"
        static let save = "checkIn.saveButton"
        /// 今天最后一条打卡的那一行（记下后再打开才有）。
        static let latest = "checkIn.latest"
        /// 感觉与精力的五档（后缀 `.1`…`.5`）。
        static let feel = "checkIn.feelOption"
        static let energy = "checkIn.energyOption"
        static let unwellBegin = "checkIn.unwellBegin"
        static let unwellBetter = "checkIn.unwellBetter"
        static let unwellRemove = "checkIn.unwellRemove"
    }

    enum Focus {
        static let endButton = "focus.endButton"
        /// What "See the numbers" on the end sheet holds, once it is open (D-UI-28).
        static let endNumbers = "focus.endNumbers"
        static let endSheet = "focus.endSheet"
        /// Focus taught at its first use (UI plan lane 3, U-10): the session entry's two lines until a walk has begun once.
        static let firstUse = "focus.firstUse"
        /// The scene Home's words while a session runs ("Focus until about 10:20 AM", D-UI-25).
        static let headline = "focus.headline"
        static let okButton = "focus.okButton"
        static let panel = "focus.panel"
        /// The session entry's timer shape: one element, the stretch's progress word as its value (28 November 2026, L13).
        static let progress = "focus.progress"
        /// "Remind me then", beside the walk that is ahead, at the first focus session (D-UI-25).
        static let remindMe = "focus.remindMe"
        static let segmentRatingStrip = "focus.segmentRatingStrip"
        static let skipButton = "focus.skipButton"

        /// 五张自评的脸（1…5）：结束弹层与走动段的自评条共用。
        static func ratingFace(_ value: Int) -> String { "focus.ratingFace." + String(value) }
    }

    /// 指向子页的行叫 `…Page`（或子页名本身，如 `alertLayers`、`hardwareChanges`），子页自己的容器叫 `…Screen`（截图巡览与审计的锚点）。
    enum Settings {
        static let alertLayers = "settings.alertLayers"
        static let alertLayersScreen = "settings.alertLayersScreen"
        static let bodyAgeToggle = "settings.bodyAgeToggle"
        static let crossSourceNotice = "settings.crossSourceNotice"
        static let dataPage = "settings.dataPage"
        static let dataScreen = "settings.dataScreen"
        static let deleteAllButton = "settings.deleteAllButton"
        static let deleteAllCancel = "settings.deleteAllCancel"
        static let deleteAllConfirm = "settings.deleteAllConfirm"
        /// 删除全部数据的确认弹层与它页头的关闭键（Field Notebook）。
        static let deleteAllClose = "settings.deleteAllClose"
        static let deleteAllSheet = "settings.deleteAllSheet"
        static let diagnosticsButton = "settings.diagnosticsButton"
        static let diagnosticsClose = "settings.diagnosticsClose"
        static let diagnosticsPreview = "settings.diagnosticsPreview"
        static let diagnosticsShare = "settings.diagnosticsShare"
        static let disconnectButton = "settings.disconnectButton"
        static let doneButton = "settings.doneButton"
        static let experimentToggle = "settings.experimentToggle"
        static let exportButton = "settings.exportButton"
        static let exportShare = "settings.exportShare"
        /// "How it works", the index's first row (D-UI-25): opens the sample day.
        static let howItWorks = "settings.howItWorks"
        static let hardwareChanges = "settings.hardwareChanges"
        static let hardwareChangesScreen = "settings.hardwareChangesScreen"
        static let healthSection = "settings.healthSection"
        /// 「Apple Health」一行与它推出的子页（Field Notebook：健康权限从根上的一节变成子页）。
        static let healthPage = "settings.healthPage"
        static let healthScreen = "settings.healthScreen"
        static let importBackupButton = "settings.importBackupButton"
        static let importJournalButton = "settings.importJournalButton"
        static let languageRow = "settings.languageRow"
        static let methodsLink = "settings.methodsLink"
        static let nightSource = "settings.nightSource"
        /// The "Night data" row's name (`LayoutDefectTests`: one line at the default text size, 2 November 2026's "Night / data").
        static let nightSourceTitle = "settings.nightSource.title"
        static let notificationPermission = "settings.notificationPermission"
        /// 备份口令弹层页头的关闭键（Field Notebook）。
        static let passphraseClose = "settings.passphraseClose"
        static let privacyPolicy = "settings.privacyPolicy"
        static let privacyPolicyScreen = "settings.privacyPolicyScreen"
        static let profileFacts = "settings.profileFacts"
        static let profilePage = "settings.profilePage"
        static let profileScreen = "settings.profileScreen"
        static let regionPicker = "settings.regionPicker"
        /// 选地区的半高弹层与它的关闭键（Field Notebook）。
        static let regionClose = "settings.regionClose"
        static let regionSheet = "settings.regionSheet"
        /// "Use my data" on the You page, while Health is put off (D-UI-25).
        static let useMyData = "settings.useMyData"
        /// 「You」页上睡眠 RHR 参照点、VO2 max 校准两行与它们推出的子页（Field Notebook：从行内输入变成子页）。
        static let rhrPage = "settings.rhrPage"
        static let rhrScreen = "settings.rhrScreen"
        static let vo2Page = "settings.vo2Page"
        static let vo2Screen = "settings.vo2Screen"
        /// Each walk-rhythm row's name and minutes, read as one element ("Reading, 40 min"; `LayoutDefectTests`: one line at the
        /// default text size, 2 November 2026's "Readin / g").
        static let rhythmRowLabel = "settings.rhythm.rowLabel"
        static let rhythmScreen = "settings.rhythmScreen"
        /// Each key of the walk-rhythm steppers (Shorter, Longer): 44 pt tall at every text size, `LayoutDefectTests`' one-line
        /// reference.
        static let rhythmStepperKey = "settings.rhythm.stepperKey"
        static let rhythmTable = "settings.rhythmTable"
        static let sceneFocus = "settings.sceneFocus"
        static let screen = "settings.screen"
        static let strainAlertsToggle = "settings.strainAlertsToggle"
        static let version = "settings.version"
        static let whoopPage = "settings.whoopPage"
        static let whoopScreen = "settings.whoopScreen"
    }

    enum Methods {
        static let disclaimer = "methods.disclaimer"
        static let experimentStatus = "methods.experimentStatus"
        /// 预报记分卡一节（§ 10，Field Notebook；巡览与审计直达 `methodsScorecard` 的锚点）。
        static let forecastScorecard = "methods.forecastScorecard"
        static let screen = "methods.screen"
    }

    /// DEBUG audit lab (`-DVScreen auditLab`, `AuditLabScreen`; read by `UITests/AuditLabTests`): the screen, and one identifier per
    /// probe text, `lab.<variant>.<n>` with a variant such as `A-hug` and n counting from 1.
    enum AuditLab {
        static let screen = "auditLab.screen"
        /// What every probe identifier starts with (the lab test finds all probes by it; the screen's own identifier does not).
        static let probePrefix = "lab."

        static func probe(_ variant: String, _ index: Int) -> String { probePrefix + variant + "." + String(index) }
    }
}

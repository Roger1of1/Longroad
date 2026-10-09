/// 界面元素的无障碍标识符（阶段 6 第 8 节）：XCUITest 只按它定位，不按文字——双语与伪语言都能跑。
///
/// 纯常量、只依赖标准库：UI 测试 target 也编这个文件（`project.yml` 的 `LongroadUITests` 源码列着它）。Task 2 一次列齐全部屏幕，
/// 车道只取用、不改名（要加新的就在对应的命名空间里追加一行，按字母排，冲突至多相邻行）。标识符的值不进目录、不给人看。
enum AccessibilityID {

    enum Root {
        static let launching = "root.launching"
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
        static let whoopConnect = "onboarding.whoopConnect"

        /// 每一步的容器（`OnboardingStep` 的 rawValue：tour、whoop、health、profile、whoopWrites、notifications、trial、finale）。
        static func step(_ rawValue: String) -> String { "onboarding.step." + rawValue }
    }

    enum Paywall {
        static let includedList = "paywall.includedList"
        static let notNowButton = "paywall.notNowButton"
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
        static let ageLine = "scene.ageLine"
        static let bottomLinks = "scene.bottomLinks"
        static let canvas = "scene.canvas"
        static let checkInLink = "scene.checkInLink"
        static let chromeLine = "scene.chromeLine"
        static let landingCard = "scene.landingCard"
        static let landingDismiss = "scene.landingDismiss"
        static let landingNotRelevant = "scene.landingNotRelevant"
        static let landingUseful = "scene.landingUseful"
        static let settingsButton = "scene.settingsButton"
        static let setupPrompt = "scene.setupPrompt"
        static let trialEndingSoon = "scene.trialEndingSoon"
    }

    /// 「我的感觉」（2026-10-08）。
    enum CheckIn {
        static let sheet = "checkIn.sheet"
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
        static let endSheet = "focus.endSheet"
        static let okButton = "focus.okButton"
        static let panel = "focus.panel"
        static let segmentRatingStrip = "focus.segmentRatingStrip"
        static let skipButton = "focus.skipButton"

        /// 五个自评小人（1…5）：结束弹层与走动段的自评条共用。
        static func ratingFace(_ value: Int) -> String { "focus.ratingFace." + String(value) }
    }

    /// 指向子页的行叫 `…Page`（或子页名本身，如 `alertLayers`、`hardwareChanges`），子页自己的容器叫 `…Screen`（截图巡览与审计的锚点）。
    enum Settings {
        static let aboutSection = "settings.aboutSection"
        static let alertLayers = "settings.alertLayers"
        static let alertLayersScreen = "settings.alertLayersScreen"
        static let bodyAgeToggle = "settings.bodyAgeToggle"
        static let crossSourceNotice = "settings.crossSourceNotice"
        static let dataPage = "settings.dataPage"
        static let dataScreen = "settings.dataScreen"
        static let deleteAllButton = "settings.deleteAllButton"
        static let deleteAllCancel = "settings.deleteAllCancel"
        static let deleteAllConfirm = "settings.deleteAllConfirm"
        static let diagnosticsButton = "settings.diagnosticsButton"
        static let diagnosticsClose = "settings.diagnosticsClose"
        static let diagnosticsPreview = "settings.diagnosticsPreview"
        static let diagnosticsShare = "settings.diagnosticsShare"
        static let disconnectButton = "settings.disconnectButton"
        static let doneButton = "settings.doneButton"
        static let experimentToggle = "settings.experimentToggle"
        static let exportButton = "settings.exportButton"
        static let exportShare = "settings.exportShare"
        static let hardwareChanges = "settings.hardwareChanges"
        static let hardwareChangesScreen = "settings.hardwareChangesScreen"
        static let healthSection = "settings.healthSection"
        static let importBackupButton = "settings.importBackupButton"
        static let importJournalButton = "settings.importJournalButton"
        static let languageRow = "settings.languageRow"
        static let methodsLink = "settings.methodsLink"
        static let nightSource = "settings.nightSource"
        static let notificationPermission = "settings.notificationPermission"
        static let privacyPolicy = "settings.privacyPolicy"
        static let privacyPolicyScreen = "settings.privacyPolicyScreen"
        static let profileFacts = "settings.profileFacts"
        static let profilePage = "settings.profilePage"
        static let profileScreen = "settings.profileScreen"
        static let regionPicker = "settings.regionPicker"
        static let rhythmScreen = "settings.rhythmScreen"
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
        static let screen = "methods.screen"
    }
}

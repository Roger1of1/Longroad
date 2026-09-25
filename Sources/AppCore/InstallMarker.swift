import Foundation

/// 删 app 之后 Keychain 里的残留（阶段 5 B 线，裁定 R-P5-B13）：iOS 删除 app 时不删它的 Keychain 项，隐私政策「删除 app 即删除全部
/// 数据」对 WHOOP 凭据不成立。App Group 随 app 一起删除，所以「App Group 里没有安装标记」= 这是一次全新安装：先删掉上一次安装留下的
/// WHOOP 凭据，再写标记。删除全部数据清掉 App Group 之后随即把标记写回（`markAfterErasure`：Keychain 已由删除本身清掉）。
///
/// 从这一版之前升级上来的安装也没有标记，但它的引导已经走完（`AppPreferences.onboardingCompleted`）：只写标记，不删——否则每个老用户
/// 升级后都得重新连一次 WHOOP。删失败（Keychain 读写被拒）不写标记，下次启动再试。
public enum InstallMarker {
    public enum Outcome: Sendable, Equatable {
        /// 标记早就在：什么也不做。
        case alreadyMarked
        /// 全新安装：删了残留凭据、写了标记。
        case sweptLeftovers
        /// 升级上来的老安装：只写标记。
        case markedExistingInstall
        /// 删残留失败：没写标记，下次再试。
        case sweepFailed
    }

    public static func run(
        defaults: SharedDefaults, onboardingCompleted: Bool, at now: Date, removeCredentials: () throws -> Void
    ) -> Outcome {
        let key = AppCoreConstants.DataRights.installMarkerDefaultsKey
        guard defaults.defaults.object(forKey: key) == nil else { return .alreadyMarked }
        guard !onboardingCompleted else {
            defaults.defaults.set(now.timeIntervalSince1970, forKey: key)
            return .markedExistingInstall
        }
        do {
            try removeCredentials()
        } catch {
            return .sweepFailed
        }
        defaults.defaults.set(now.timeIntervalSince1970, forKey: key)
        return .sweptLeftovers
    }

    /// 删除全部数据清掉 App Group 之后把标记写回（阶段 5 收口闸，R-P5-B11 × B13）：删除这一步自己清了 Keychain（失败时由墓碑续做清），
    /// 这台安装不再有「上一次安装的残留」。不写回的话，删除之后在同一进程里重新走引导、连上 WHOOP，引导走完之前进程被回收，下次启动的
    ///「没有标记 + 引导没走完」就把刚连上的凭据当残留删掉。
    public static func markAfterErasure(defaults: SharedDefaults, at now: Date) {
        defaults.defaults.set(now.timeIntervalSince1970, forKey: AppCoreConstants.DataRights.installMarkerDefaultsKey)
    }
}

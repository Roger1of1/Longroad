import Foundation

/// 删 app 之后 Keychain 里的残留（阶段 5 B 线，裁定 R-P5-B13）：iOS 删除 app 时不删它的 Keychain 项，隐私政策「删除 app 即删除全部
/// 数据」对 WHOOP 凭据不成立。App Group 随 app 一起删除，所以「App Group 里没有安装标记」= 这是一次全新安装（或删除全部数据之后）：
/// 先删掉上一次安装留下的 WHOOP 凭据，再写标记。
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
}

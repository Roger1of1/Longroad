import Foundation

extension AppCoreConstants {

    // MARK: - 规格 11.3、阶段 6 裁定 R-P6-7：WHOOP 连接方式

    public enum Whoop {
        /// 裁定值，规格未给：连接步骤现在的画法。WHOOP 回信（PKCE 或登录中继）之前是开发者凭据；换成一键登录只改这一处
        ///（DEBUG 的 `-DVWhoopConnect oneTap` 只预览将来的画法，不改这里）。
        public static let connectMethod: WhoopConnectMethod = .developerCredentials
    }
}

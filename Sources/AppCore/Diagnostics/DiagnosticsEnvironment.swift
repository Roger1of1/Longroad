import Foundation

/// 诊断报告里关于 app 与设备的四项（app target 从 `Bundle`、`utsname`、`UIDevice` 取来交进来；AppCore 不碰 UIKit）。
/// 机型是型号标识（如 `iPhone18,1`），不是用户给设备起的名字。
public struct DiagnosticsEnvironment: Sendable, Equatable {
    public let appVersion: String
    public let buildNumber: String
    public let deviceModel: String
    public let osVersion: String

    public init(appVersion: String, buildNumber: String, deviceModel: String, osVersion: String) {
        self.appVersion = appVersion
        self.buildNumber = buildNumber
        self.deviceModel = deviceModel
        self.osVersion = osVersion
    }
}

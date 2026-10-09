import Foundation

/// 设置 About 的版本行（阶段 6 Task 7）：`CFBundleShortVersionString (CFBundleVersion)`，如「1.0.0 (412)」。纯函数。
///
/// 两个值来自 `Bundle.main` 的 Info.plist（`MARKETING_VERSION` 与按提交数注入的 `CURRENT_PROJECT_VERSION`，`tools/generate-project.sh`）。
/// 构建号缺、为空或与版本号相同时只显示版本号；版本号缺或为空 → nil（视图不放这一行，不显示一个空值）。
public enum AppVersionText {

    public static func display(shortVersion: String?, build: String?) -> String? {
        guard let version = trimmed(shortVersion) else { return nil }
        guard let build = trimmed(build), build != version else { return version }
        return version + " (" + build + ")"
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespaces), !value.isEmpty else { return nil }
        return value
    }
}

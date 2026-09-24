import Foundation
import Ingestion
import Storage

/// 手机上的用户设置（`ProfileSettings`）——它存在 App Group 的 UserDefaults 里，**不在** SQLite 库里：
/// 设备上的文件是 App Group 容器的 `Library/Preferences/group.com.thinkspace.dualvitals.plist`，
/// `tools/pull-device-store.sh` 把它与库一起拷到 `default.store` 旁边。
///
/// 建行要用其中两项，与手机同一条路：假日区域（`HolidayRegion.calendar(settings:locale:)`）与 WHOOP 换设备时刻
///（`ProfileSettings.whoopHardwareChanges`）；年龄一节还用 VO2 max 校准与 RHR 参照。没有这个文件（旧版拷库脚本、或拷失败）时
/// 退回默认 `ProfileSettings()`，报告头里标明——默认值下假日区域跟随设备地区、没有换设备时刻，可能与手机不同。
public struct InspectSettings: Sendable, Equatable {
    /// 解出来的设置；读不到时是默认值。
    public let profile: ProfileSettings
    /// 从哪来（报告头原样说明）。
    public let origin: Origin

    public init(profile: ProfileSettings, origin: Origin) {
        self.profile = profile
        self.origin = origin
    }

    /// 设置的来源。
    public enum Origin: Sendable, Equatable {
        /// 从这个 plist 的 `ProfileSettings.defaultsKey` 解出来的。
        case plist(path: String)
        /// plist 在，但里面没有 `ProfileSettings.defaultsKey`：设置页从没保存过——手机上同样是默认值，不算偏差。
        case plistWithoutProfile(path: String)
        /// plist 在，但读不出或解不开：按默认值（手机上 `ProfileSettings.load` 同样退回默认，但这更可能是拷坏了）。
        case unreadable(path: String, reason: String)
        /// 找过这些位置，都没有 plist。
        case missing(searched: [String])
        /// 测试直接喂内存库、没有设置文件可言。
        case notProvided
    }

    /// 默认设置、来源「未提供」（`InspectStoreLoader.load(from:source:)` 的缺省）。
    public static let notProvided = InspectSettings(profile: ProfileSettings(), origin: .notProvided)

    /// App Group UserDefaults 在磁盘上的文件名（`<suite 名>.plist`）。
    public static let plistFileName = VitalsSchema.appGroupIdentifier + ".plist"

    /// 真的读到了用户保存过的设置（报告头据此决定要不要打警示）。
    public var isFromDevice: Bool {
        if case .plist = origin { return true }
        return false
    }

    /// 按顺序找 plist：`explicit`（命令行 `--settings`）> 给的目录 > `default.store` 所在目录 > 给的目录下的
    /// `Library/Preferences/`（整个 App Group 容器拷下来时）。`explicit` 给了就只认它，不再往下找——用户点名的文件不在是错，不该悄悄换一个。
    public static func candidates(explicit: URL?, givenDirectory: URL, storeDirectory: URL) -> [URL] {
        if let explicit { return [explicit] }
        let urls = [
            givenDirectory.appendingPathComponent(plistFileName),
            storeDirectory.appendingPathComponent(plistFileName),
            givenDirectory.appendingPathComponent("Library/Preferences", isDirectory: true).appendingPathComponent(plistFileName),
        ]
        var seen = Set<String>()
        return urls.filter { seen.insert($0.standardizedFileURL.path).inserted }
    }

    /// 在 `candidates` 里取第一个存在的文件读；都不存在 → `.missing`。
    public static func load(candidates: [URL]) -> InspectSettings {
        let fileManager = FileManager.default
        guard let url = candidates.first(where: { fileManager.fileExists(atPath: $0.path) }) else {
            return InspectSettings(profile: ProfileSettings(), origin: .missing(searched: candidates.map(\.path)))
        }
        return load(plistAt: url)
    }

    /// 读一个 UserDefaults 的 plist 文件（二进制或 XML 都行）。解码与 `ProfileSettings.load(from:)` 同一口径：
    /// 键 `ProfileSettings.defaultsKey` 的值是 `JSONEncoder` 默认策略编出的 JSON（`Data`），用默认策略的 `JSONDecoder` 解。
    /// 不经 `UserDefaults(suiteName:)`：那会把这台 Mac 自己的偏好域牵扯进来（还可能写 `~/Library/Preferences`）。
    public static func load(plistAt url: URL) -> InspectSettings {
        let path = url.path
        let root: Any
        do {
            let data = try Data(contentsOf: url)
            root = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        } catch {
            return InspectSettings(profile: ProfileSettings(), origin: .unreadable(path: path, reason: String(describing: error)))
        }
        guard let dictionary = root as? [String: Any] else {
            return InspectSettings(profile: ProfileSettings(), origin: .unreadable(path: path, reason: "顶层不是字典"))
        }
        guard let value = dictionary[ProfileSettings.defaultsKey] else {
            return InspectSettings(profile: ProfileSettings(), origin: .plistWithoutProfile(path: path))
        }
        guard let data = value as? Data else {
            return InspectSettings(
                profile: ProfileSettings(), origin: .unreadable(path: path, reason: "`\(ProfileSettings.defaultsKey)` 不是 Data")
            )
        }
        do {
            let profile = try JSONDecoder().decode(ProfileSettings.self, from: data)
            return InspectSettings(profile: profile, origin: .plist(path: path))
        } catch {
            return InspectSettings(profile: ProfileSettings(), origin: .unreadable(path: path, reason: String(describing: error)))
        }
    }
}

import Foundation
import Ingestion
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// 用户设置（App Group UserDefaults 的 plist）：dv-inspect 找到它、解出 `ProfileSettings`，建行时的假日区域与换设备时刻与手机同源
///（`HolidayRegion.calendar(settings:locale:)`、`ProfileSettings.whoopHardwareChanges`）；没有时退回默认并在报告头标明。
///
/// 合成历史从 2026-09-01（周二，东八区）起每夜一行，第 d 行的夜锚点日是 9 月 1 日 + d 天：第 6 行 = 9 月 7 日（周一，美国劳动节），
/// 第 19 行 = 9 月 20 日（周日，中国国庆调休上班日）。
/// 串行：建 `ModelContainer` 的 suite 都要 `.serialized`。
@Suite("用户设置：App Group plist → 假日区域与换设备日期", .serialized)
struct InspectSettingsTests {

    /// 2026-10-01 12:00 +08:00（设置页只选日期时存当地当天 12:00）→ 第 30 行（10 月 1 日晚入睡的那一夜）是新设备的第一夜。
    static let hardwareChange = Date(timeIntervalSince1970: SyntheticWhoop.epoch + 30 * 86_400 + 12 * 3_600 - SyntheticWhoop.offset)

    private static func temporaryDirectory(_ label: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("InspectSettingsTests-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// 按手机的写法落一份 plist：`ProfileSettings.save(to:)` 写进一个临时 suite，取出整个持久域（与 cfprefsd 落盘的是同一个字典），
    /// 再加一个无关的键（真实 plist 里还有别的偏好），以二进制 plist 写到 `url`。
    private static func writeDevicePlist(_ settings: ProfileSettings, to url: URL) throws {
        let suiteName = "InspectSettingsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        settings.save(to: defaults)
        var domain = try #require(defaults.persistentDomain(forName: suiteName))
        domain["app.preferences.unrelated"] = true
        let data = try PropertyListSerialization.data(fromPropertyList: domain, format: .binary, options: 0)
        try data.write(to: url)
    }

    /// 在 `directory/default.store` 落一个库并灌入 70 夜的合成历史。
    private static func writeStore(in directory: URL) async throws -> VitalsStore {
        let url = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: url))
        try await SyntheticWhoop.documented(days: 70).ingest(into: store)
        return store
    }

    // MARK: - plist 解码

    @Test("plist 里的 profile.settings 解出与手机保存的同一份设置；二进制与 XML 都认；没有这个键、文件坏了各有说法")
    func decodesDevicePlist() throws {
        let directory = try Self.temporaryDirectory("decode")
        defer { try? FileManager.default.removeItem(at: directory) }
        let settings = ProfileSettings(
            isRegularlyTrained: true, lifeTableRegion: "JP", vo2MaxCalibration: 48, whoopHardwareChanges: [Self.hardwareChange]
        )
        let binary = directory.appendingPathComponent("binary.plist")
        try Self.writeDevicePlist(settings, to: binary)
        let loaded = InspectSettings.load(plistAt: binary)
        #expect(loaded.profile == settings)
        #expect(loaded.origin == .plist(path: binary.path))
        #expect(loaded.isFromDevice)

        // XML 形式（用 plutil 转过的、或手工编辑的）同样认。
        let xml = directory.appendingPathComponent("xml.plist")
        let domain = try #require(
            PropertyListSerialization.propertyList(from: Data(contentsOf: binary), format: nil) as? [String: Any]
        )
        try PropertyListSerialization.data(fromPropertyList: domain, format: .xml, options: 0).write(to: xml)
        #expect(InspectSettings.load(plistAt: xml).profile == settings)

        // 没有 profile.settings：设置页从没保存过——默认设置，与手机相同，不算读自设备。
        let empty = directory.appendingPathComponent("empty.plist")
        try PropertyListSerialization.data(fromPropertyList: ["other": 1], format: .binary, options: 0).write(to: empty)
        let withoutProfile = InspectSettings.load(plistAt: empty)
        #expect(withoutProfile.profile == ProfileSettings())
        #expect(withoutProfile.origin == .plistWithoutProfile(path: empty.path))
        #expect(!withoutProfile.isFromDevice)

        // 文件坏了 / 值不是 JSON：默认设置，来源标明读不出。
        let garbage = directory.appendingPathComponent("garbage.plist")
        try Data("not a plist".utf8).write(to: garbage)
        guard case .unreadable = InspectSettings.load(plistAt: garbage).origin else {
            Issue.record("坏文件应当是 unreadable")
            return
        }
        let badValue = directory.appendingPathComponent("bad-value.plist")
        try PropertyListSerialization.data(
            fromPropertyList: [ProfileSettings.defaultsKey: Data("{}".utf8)], format: .binary, options: 0
        ).write(to: badValue)
        let undecodable = InspectSettings.load(plistAt: badValue)
        #expect(undecodable.profile == ProfileSettings())
        guard case .unreadable = undecodable.origin else {
            Issue.record("解不开的 JSON 应当是 unreadable")
            return
        }
    }

    @Test("找 plist 的顺序：--settings 点名的只认它；否则给的目录、default.store 所在目录、给的目录下的 Library/Preferences；都没有记下找过哪些")
    func candidateOrder() throws {
        let given = URL(fileURLWithPath: "/tmp/dv-store", isDirectory: true)
        let nested = given.appendingPathComponent("VitalsStore", isDirectory: true)
        let name = "group.com.thinkspace.dualvitals.plist"
        #expect(InspectSettings.plistFileName == name)
        #expect(InspectSettings.candidates(explicit: nil, givenDirectory: given, storeDirectory: nested).map(\.path) == [
            "/tmp/dv-store/\(name)", "/tmp/dv-store/VitalsStore/\(name)", "/tmp/dv-store/Library/Preferences/\(name)",
        ])
        // 给的就是 store 目录时不重复。
        #expect(InspectSettings.candidates(explicit: nil, givenDirectory: given, storeDirectory: given).count == 2)
        let explicit = URL(fileURLWithPath: "/elsewhere/settings.plist")
        #expect(InspectSettings.candidates(explicit: explicit, givenDirectory: given, storeDirectory: nested) == [explicit])

        let missing = InspectSettings.load(candidates: [URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).plist")])
        #expect(missing.profile == ProfileSettings())
        guard case .missing(let searched) = missing.origin else {
            Issue.record("都不存在应当是 missing")
            return
        }
        #expect(searched.count == 1)
    }

    // MARK: - 从拷下来的目录读到建行

    @Test("plist 在 default.store 旁边：读到设置页选的 US 与换设备日期——第 6 行（劳动节）不是工作日、第 30 行标为更换行；报告头列出区域与日期")
    func storeDirectoryWithPlistDrivesRows() async throws {
        let directory = try Self.temporaryDirectory("with-plist")
        defer { try? FileManager.default.removeItem(at: directory) }
        _ = try await Self.writeStore(in: directory)
        let settings = ProfileSettings(lifeTableRegion: "US", whoopHardwareChanges: [Self.hardwareChange])
        try Self.writeDevicePlist(settings, to: directory.appendingPathComponent(InspectSettings.plistFileName))

        let dataset = try await InspectStoreLoader.load(storeDirectory: directory)
        #expect(dataset.settings.profile == settings)
        #expect(dataset.settings.origin == .plist(path: directory.appendingPathComponent(InspectSettings.plistFileName).path))

        // 设置页的选择优先于设备地区（这里故意给 CN）。
        let options = InspectOptions(includesForecastSweep: false, deviceRegion: .init(code: "CN", source: .commandLine))
        let analysis = InspectAnalysis(dataset: dataset, options: options)
        #expect(analysis.holidayRegion == "US")
        #expect(analysis.holidays.region == "US")
        #expect(analysis.rows.count == 70)
        #expect(analysis.rows[6].isWorkday == false)    // 2026-09-07 劳动节（周一）
        #expect(analysis.rows[5].isWorkday == false)    // 周日
        #expect(analysis.rows[7].isWorkday == true)     // 周二
        #expect(analysis.rows[5].labels.contains(.weekend))   // 周日夜：次日劳动节休息 → WEEKEND
        #expect(analysis.rows.indices.filter { analysis.rows[$0].hardwareChanged } == [30])

        let header = InspectReport.header(analysis)
        #expect(header.contains("- 用户设置：读自 `\(directory.appendingPathComponent(InspectSettings.plistFileName).path)`"))
        #expect(header.contains("- 假日区域（工作日二值项与 WEEKEND 标签）：**US**（设置页选的）；按规则生成（US-federal-observed.v1，1986 年起每一年）。"))
        #expect(header.contains("- WHOOP 换设备日期（建行时标 `hardwareChanged`）：2026-10-01 12:00 +08:00 → 第 30 行（周期 c30）。"))
    }

    @Test("设置页没选区域：跟随设备地区——命令行 --region CN 时 9 月 20 日（调休上班的周日）是工作日；没有设备地区时只判星期")
    func unsetRegionFollowsDeviceRegion() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await SyntheticWhoop.documented(days: 70).ingest(into: store)
        let settings = InspectSettings(profile: ProfileSettings(), origin: .plist(path: "/tmp/p.plist"))
        let dataset = try await InspectStoreLoader.load(from: store, source: .inMemory, settings: settings)

        let china = InspectAnalysis(
            dataset: dataset, options: InspectOptions(includesForecastSweep: false, deviceRegion: .init(code: "cn", source: .commandLine))
        )
        #expect(china.holidayRegion == "CN")
        #expect(china.rows[19].isWorkday == true)    // 2026-09-20 周日，国庆调休上班
        #expect(china.rows[30].isWorkday == false)   // 2026-10-01 国庆
        #expect(InspectReport.header(china).contains("**CN**（设置页没选，跟随设备地区：CN（命令行 `--region`））"))

        let thisMac = InspectAnalysis(
            dataset: dataset, options: InspectOptions(includesForecastSweep: false, deviceRegion: .init(code: "US", source: .thisMac))
        )
        #expect(thisMac.holidayRegion == "US")
        #expect(InspectReport.header(thisMac).contains("这里取**这台 Mac** 的地区"))

        let none = InspectAnalysis(dataset: dataset, options: InspectOptions(includesForecastSweep: false))
        #expect(none.holidayRegion == HolidayCalendar.weekdayOnlyRegion)
        #expect(none.holidays == .weekdayOnly)
        #expect(none.rows[19].isWorkday == false)    // 只判星期：周日
        #expect(none.rows[6].isWorkday == true)      // 只判星期：周一
    }

    @Test("没有 plist：按默认设置（不标更换行、区域跟随设备地区），报告头警示并说明怎么补；--settings 点名的文件不存在直接报错")
    func missingPlistFallsBackAndWarns() async throws {
        let directory = try Self.temporaryDirectory("no-plist")
        defer { try? FileManager.default.removeItem(at: directory) }
        _ = try await Self.writeStore(in: directory)

        let dataset = try await InspectStoreLoader.load(storeDirectory: directory)
        #expect(dataset.settings.profile == ProfileSettings())
        guard case .missing(let searched) = dataset.settings.origin else {
            Issue.record("没有 plist 应当是 missing")
            return
        }
        #expect(searched.contains(directory.appendingPathComponent(InspectSettings.plistFileName).path))

        let analysis = InspectAnalysis(
            dataset: dataset, options: InspectOptions(includesForecastSweep: false, deviceRegion: .init(code: "US", source: .thisMac))
        )
        #expect(!analysis.rows.contains { $0.hardwareChanged })
        #expect(analysis.holidayRegion == "US")
        let header = InspectReport.header(analysis)
        #expect(header.contains("- ⚠ 用户设置：**没有** `group.com.thinkspace.dualvitals.plist`"))
        #expect(header.contains("`tools/pull-device-store.sh` 会把它与库一起拷下来"))
        #expect(header.contains("- WHOOP 换设备日期：无（设置里没有登记）。"))

        let named = directory.appendingPathComponent("absent.plist")
        await #expect(throws: InspectStoreLoader.LoadError.missingSettingsFile(named.path)) {
            _ = try await InspectStoreLoader.load(storeDirectory: directory, settingsFile: named)
        }
    }
}

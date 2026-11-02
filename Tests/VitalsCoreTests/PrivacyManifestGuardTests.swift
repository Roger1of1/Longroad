import Foundation
import Testing

/// Source guards for the privacy manifests (`App/PrivacyInfo.xcprivacy`, `Widget/PrivacyInfo.xcprivacy`; docs/release/
/// app-store-submission.md, "Pre-submission self-check"). Apple's "Describing use of required reason API" lists five API
/// categories and the reasons each accepts; App Store Connect refuses an upload whose code uses one without declaring it.
/// These tests read the sources, so they run on Linux: the app links every shipped package, so its manifest must declare every
/// category the shipped code uses. Whether the widget's executable keeps such code after dead stripping only the built binary
/// says: `tools/check-release-harness.sh` checks both bundles on the Mac.
@Suite("Source: the privacy manifests declare the required-reason APIs the code uses")
struct PrivacyManifestGuardTests {

    /// The approved reasons per category, as Apple lists them (NSPrivacyAccessedAPITypeReasons, checked 31 October 2026; re-read
    /// on 1 November 2026 for research PR-3: still these five categories and 17 reasons).
    static let approvedReasons: [String: Set<String>] = [
        "NSPrivacyAccessedAPICategoryFileTimestamp": ["DDA9.1", "C617.1", "3B52.1", "0A2A.1"],
        "NSPrivacyAccessedAPICategorySystemBootTime": ["35F9.1", "8FFB.1", "3D61.1"],
        "NSPrivacyAccessedAPICategoryDiskSpace": ["85F4.1", "E174.1", "7D9E.1", "B728.1"],
        "NSPrivacyAccessedAPICategoryActiveKeyboards": ["3EC4.1", "54BD.1"],
        "NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1", "1C8F.1", "C56D.1", "AC6B.1"],
    ]

    /// One API Apple lists, as it appears in Swift source: a literal that every use contains (a cheap first filter) and the
    /// regular expression a line must match.
    struct API {
        let literal: String
        let pattern: String
    }

    /// The APIs Apple lists per category (NSPrivacyAccessedAPIType).
    static let apis: [String: [API]] = [
        "NSPrivacyAccessedAPICategoryFileTimestamp": [
            API(literal: "creationDate", pattern: #"\bcreationDate"#),
            API(literal: "odificationDate", pattern: #"\b(m|fileM|contentM)odificationDate"#),
            API(literal: "getattrlist", pattern: #"\bf?getattrlist"#),
            API(literal: "stat(", pattern: #"\b[fl]?stat\("#),
            API(literal: "statat(", pattern: #"\bfstatat\("#),
        ],
        "NSPrivacyAccessedAPICategorySystemBootTime": [
            API(literal: "systemUptime", pattern: #"\bsystemUptime\b"#),
            API(literal: "mach_absolute_time", pattern: #"\bmach_absolute_time\b"#),
        ],
        "NSPrivacyAccessedAPICategoryDiskSpace": [
            API(literal: "volumeAvailableCapacity", pattern: #"\bvolumeAvailableCapacity"#),
            API(literal: "volumeTotalCapacity", pattern: #"\bvolumeTotalCapacity"#),
            API(literal: "systemSize", pattern: #"\bsystemSize\b"#),
            API(literal: "systemFreeSize", pattern: #"\bsystemFreeSize\b"#),
            API(literal: "statfs(", pattern: #"\bf?statfs\("#),
            API(literal: "statvfs(", pattern: #"\bf?statvfs\("#),
        ],
        "NSPrivacyAccessedAPICategoryActiveKeyboards": [
            API(literal: "activeInputModes", pattern: #"\bactiveInputModes\b"#),
        ],
        "NSPrivacyAccessedAPICategoryUserDefaults": [
            API(literal: "UserDefaults", pattern: #"\bUserDefaults\b"#),
        ],
    ]

    /// The folders whose code ships in the app: the app target, the shared sources, and every package except the replay lab and
    /// the inspection tools, which the app does not link.
    static let shippedFolders: [String] = {
        let notShipped: Set<String> = ["EngineReplayCLI", "EngineReplayLab", "InspectCore", "lr-inspect"]
        let sources = RepositorySources.root.appendingPathComponent("Sources")
        let packages = (try? FileManager.default.contentsOfDirectory(atPath: sources.path)) ?? []
        return ["App", "Shared"] + packages.filter { !notShipped.contains($0) && !$0.hasPrefix(".") }.sorted().map { "Sources/" + $0 }
    }()

    /// `NSPrivacyAccessedAPITypes` of a manifest: category → declared reasons.
    static func declaredCategories(_ path: String) throws -> [String: [String]] {
        let data = try Data(contentsOf: RepositorySources.root.appendingPathComponent(path))
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        let manifest = try #require(plist, "\(path) is not a dictionary")
        let entries = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]], "\(path): no NSPrivacyAccessedAPITypes")
        var declared: [String: [String]] = [:]
        for entry in entries {
            let category = try #require(entry["NSPrivacyAccessedAPIType"] as? String, "\(path): an entry without a type")
            let reasons = try #require(entry["NSPrivacyAccessedAPITypeReasons"] as? [String], "\(path): \(category) without reasons")
            #expect(declared[category] == nil, "\(path) declares \(category) twice")
            declared[category] = reasons
        }
        return declared
    }

    /// The categories the shipped code uses, each with the first file that uses it. Comment lines are skipped.
    static func usedCategories() throws -> [String: String] {
        var used: [String: String] = [:]
        let files = try RepositorySources.swiftFiles(in: shippedFolders)
        for (category, list) in apis {
            for api in list {
                // Simple word boundaries: under the default (Unicode) rules "processInfo.systemUptime" is one word.
                let regex: Regex<AnyRegexOutput> = try Regex(api.pattern).wordBoundaryKind(.simple)
                let candidates = files.filter { $0.source.contains(api.literal) }
                let first = candidates.first { file in
                    file.source.split(separator: "\n").contains { line in
                        !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") && line.firstMatch(of: regex) != nil
                    }
                }
                if let first, used[category] == nil {
                    used[category] = first.path
                }
            }
        }
        return used
    }

    @Test("App/PrivacyInfo.xcprivacy declares every required-reason API category the shipped code uses (systemUptime since the store compaction, UserDefaults)")
    func appManifestCoversTheCode() throws {
        let declared = try Self.declaredCategories("App/PrivacyInfo.xcprivacy")
        let used = try Self.usedCategories()
        for (category, file) in used.sorted(by: { $0.key < $1.key }) {
            #expect(declared[category] != nil, "\(file) uses \(category), which App/PrivacyInfo.xcprivacy does not declare")
        }
        // Today's uses, so that a change in the scan itself shows up here.
        #expect(Set(used.keys) == ["NSPrivacyAccessedAPICategoryUserDefaults", "NSPrivacyAccessedAPICategorySystemBootTime"], "\(used)")
    }

    @Test("Both manifests declare only Apple's categories, each with at least one of its approved reasons and no other")
    func reasonsAreApproved() throws {
        for path in ["App/PrivacyInfo.xcprivacy", "Widget/PrivacyInfo.xcprivacy"] {
            let declared = try Self.declaredCategories(path)
            for (category, reasons) in declared {
                let approved = try #require(Self.approvedReasons[category], "\(path): \(category) is not one of Apple's categories")
                #expect(!reasons.isEmpty, "\(path): \(category) gives no reason")
                #expect(Set(reasons).isSubset(of: approved), "\(path): \(category) gives \(reasons); Apple approves \(approved.sorted())")
            }
        }
    }

    @Test("The widget declares the App Group defaults it reads (1C8F.1) and not the app-only reason, and the boot time its linked Storage references (35F9.1)")
    func widgetDeclaresTheAppGroupDefaults() throws {
        let declared = try Self.declaredCategories("Widget/PrivacyInfo.xcprivacy")
        #expect(declared["NSPrivacyAccessedAPICategoryUserDefaults"] == ["1C8F.1"], "\(declared)")
        // The widget links Storage, so its executable references the compaction's systemUptime (release harness, 1 November 2026).
        #expect(declared["NSPrivacyAccessedAPICategorySystemBootTime"] == ["35F9.1"], "\(declared)")
        let widget = try RepositorySources.swiftFiles(in: ["Widget"])
        #expect(!widget.contains { $0.source.contains("UserDefaults.standard") }, "the widget reads its own standard defaults (CA92.1)")
    }
}

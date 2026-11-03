import Foundation
import Testing

/// Research BG-1 (1 November 2026): signposts mark the app's work, never the pure engines'. The engines are pure values that
/// read no clock and import no `os` (architecture, section 1), so that the same observations give bitwise the same output on
/// every platform; a signpost inside them would also sit in a per-day or per-bucket loop. Each subsystem that signposts declares
/// its signposters in one file, under the app's subsystem and one of a few categories.
@Suite("Source: signposts stay out of the pure engines; one signposter file per subsystem (research BG-1)")
struct SignpostGuardTests {

    /// The pure packages (architecture, sections 3 and 7): built and tested on Linux, free of `os`.
    static let pureFolders = [
        "Sources/VitalsCore", "Sources/ModelEngine", "Sources/AgeEngine", "Sources/SceneEngine", "Sources/Insights",
        "Sources/ActionEngine", "Sources/Experiment", "Sources/FocusSession", "Sources/FigureRig",
    ]

    /// The signposter files, one per subsystem that signposts.
    static let signposterFiles: Set<String> = [
        "Sources/AppCore/Diagnostics/AppCoreSignposts.swift",
        "Sources/HealthKitSource/HealthKitSignposts.swift",
        "Sources/SceneRendering/SceneRenderingSignposts.swift",
        "Sources/Ingestion/IngestionSignposts.swift",
        "Sources/Storage/StorageSignposts.swift",
        "Sources/WidgetCore/WidgetSignposts.swift",
    ]

    /// The categories under `com.longroad.app` (`figure`: the figure's Metal path, 3 November 2026).
    static let categories: Set<String> = ["pipeline", "healthkit", "engine", "store", "widget", "figure"]

    @Test("ModelEngine, SceneEngine, AgeEngine, Insights and the other pure packages import no os and use no signpost or logger")
    func pureEnginesStayFreeOfOS() throws {
        let files = try RepositorySources.swiftFiles(in: Self.pureFolders)
        for folder in ["Sources/ModelEngine/", "Sources/SceneEngine/", "Sources/AgeEngine/", "Sources/Insights/"] {
            #expect(files.contains { $0.path.hasPrefix(folder) }, "premise: the guard sees \(folder)")
        }
        let forbiddenModules: Set<String> = ["os", "os.log", "OSLog", "MetricKit"]
        let markers = ["OSSignposter", "OSSignpost", "os_signpost", "mxSignpost", "beginInterval(", "emitEvent(", "Logger(", "OSLog("]
        for (path, source) in files {
            for line in source.split(separator: "\n") {
                let words = line.trimmingCharacters(in: .whitespaces).split(separator: " ")
                guard let importIndex = words.firstIndex(of: "import"), importIndex + 1 < words.count else { continue }
                // `import os`, `@testable import os`, `import struct os.Logger`: the module is the last word's first component.
                let module = words[words.count - 1].split(separator: ".").first.map(String.init) ?? ""
                #expect(!forbiddenModules.contains(module), "\(path): \(line)")
            }
            for marker in markers {
                #expect(!source.contains(marker), "\(path) uses \(marker)")
            }
        }
    }

    @Test("Every OSSignposter is declared in its subsystem's signposter file, under com.longroad.app, with a known category")
    func signpostersAreDeclaredInOnePlace() throws {
        // `Sources/os/` exists only in the Linux check's worktree: the `os` stand-in that run.sh copies there.
        let files = try RepositorySources.swiftFiles(in: ["Sources", "App", "Widget", "Shared"]).filter { !$0.path.hasPrefix("Sources/os/") }
        let declaring = files.filter { $0.source.contains("OSSignposter(") }
        #expect(Set(declaring.map(\.path)) == Self.signposterFiles)
        for (path, source) in declaring {
            let all = source.matches(of: /OSSignposter\(/).count
            let declared = source.matches(of: /OSSignposter\(subsystem: "([^"]*)", category: "([^"]*)"\)/)
            #expect(declared.count == all && all > 0, "\(path): every signposter names its subsystem and category")
            for match in declared {
                #expect(match.output.1 == "com.longroad.app", "\(path)")
                #expect(Self.categories.contains(String(match.output.2)), "\(path): category \(match.output.2)")
            }
        }
    }
}

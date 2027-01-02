import Foundation
import Testing

/// Source guard for a widget's first picture (26 November 2026; Roger, TestFlight 2153.2: "小组件刚下载的时候 … 我会看到黑屏，
/// 然后一个方块儿，然后过几秒才能显示正常的画面"). Before a widget's first timeline arrives, WidgetKit draws the entry of its
/// provider's `placeholder(in:)` under `.redacted(reason: .placeholder)`, which masks every image and every text into a grey
/// block of its size: the drawn still became a box. So every Home Screen widget's placeholder is the gallery's sample (made up,
/// no one's data), built as one (`isSample: true`), and its configuration lifts the mask for a sample (`.unredactedSample(`),
/// or, for a widget that draws no one's data in any entry (the touch test), for every entry (`.unredacted()`).
/// docs/handoffs/widget-animation.md, "Pitfall: black, then a box, before the first picture". Reads the sources, so it runs on
/// Linux too.
@Suite("Source: every widget's placeholder is a sample drawn unredacted (no grey blocks before the first timeline)")
struct WidgetPlaceholderGuardTests {

    @Test("every StaticConfiguration in Widget/ lifts the placeholder's mask: .unredactedSample( for its sample, or .unredacted() where no entry is anyone's data")
    func configurationsLiftTheMask() throws {
        let files = try RepositorySources.swiftFiles(in: ["Widget"]).filter { $0.source.contains("StaticConfiguration(") }
        #expect(files.map(\.path).sorted() == [
            "Widget/DrawnFigure/DrawnFigureWidget.swift", "Widget/DrawnFigure/TouchTestWidget.swift", "Widget/SceneWidget.swift",
        ], "a widget added or moved: give its placeholder the same care")
        for file in files {
            let configuration: String = Self.text(of: file.source, from: "StaticConfiguration(", to: ".configurationDisplayName")
            #expect(
                configuration.contains(".unredactedSample(entry.") || configuration.contains(".unredacted()"),
                "\(file.path): its placeholder would be drawn masked into grey blocks"
            )
        }
    }

    @Test("every placeholder(in:) in Widget/ returns the gallery's sample (isSample: true)")
    func placeholdersAreSamples() throws {
        let files = try RepositorySources.swiftFiles(in: ["Widget"])
        let providers = files.filter { $0.source.contains("func placeholder(in context: Context)") }
        #expect(providers.map(\.path).sorted() == [
            "Widget/DrawnFigure/DrawnFigureTimelineProvider.swift", "Widget/DrawnFigure/DrawnFilmTimelineProvider.swift",
            "Widget/SceneTimelineProvider.swift",
        ])
        for file in providers {
            let body: String = Self.text(of: file.source, from: "func placeholder(in context: Context)", to: "\n    }\n")
            // The drawn widget's provider makes the sample in a function of its own, which the gallery's snapshot asks too.
            let made: String = body.contains("Self.sample(at:")
                ? Self.text(of: file.source, from: "private static func sample(at date: Date)", to: "\n    }\n") : body
            #expect(made.contains("isSample: true"), "\(file.path): \(made)")
            let entries: Int = made.components(separatedBy: "SceneEntry(").count - 1
            #expect(made.components(separatedBy: "isSample: true").count - 1 >= entries, "\(file.path): an entry that is no sample")
        }
        for (name, entry) in [("DrawnFigure", "DrawnFigureEntry"), ("DrawnFilm", "DrawnFilmTimelineEntry")] {
            let drawn: String = try #require(files.first { $0.path == "Widget/DrawnFigure/\(name)TimelineProvider.swift" }).source
            let drawnSnapshot: String = Self.text(of: drawn, from: "func getSnapshot(", to: "\n    }\n")
            #expect(drawnSnapshot.contains("guard !context.isPreview else {\n            let entry: \(entry) = Self.sample(at: started)"))
        }
        // The gallery's snapshot is the same sample.
        let scene: String = try #require(files.first { $0.path == "Widget/SceneTimelineProvider.swift" }).source
        let snapshot: String = Self.text(of: scene, from: "func getSnapshot(", to: "\n    }\n")
        #expect(snapshot.contains("if context.isPreview") && snapshot.contains(".gallery(at: Date()), isSample: true"))
    }

    @Test("the modifier lifts the mask for a sample only: every other entry keeps the system's redaction (the private caption and line)")
    func onlyASampleIsUnredacted() throws {
        let url: URL = RepositorySources.root.appendingPathComponent("Widget/Views/WidgetSample.swift")
        let source: String = try String(contentsOf: url, encoding: .utf8)
        let body: String = Self.text(of: source, from: "func unredactedSample(_ isSample: Bool) -> some View {", to: "\n    }\n")
        #expect(body.contains("if isSample {\n            self.unredacted()\n        } else {\n            self\n        }"), "\(body)")
    }

    /// `source` from the first `start` to the end of the first `end` after it; empty when `start` is missing.
    static func text(of source: String, from start: String, to end: String) -> String {
        guard let from = source.range(of: start) else { return "" }
        let rest: Substring = source[from.lowerBound...]
        guard let to = rest.range(of: end) else { return String(rest) }
        return String(rest[..<to.upperBound])
    }
}

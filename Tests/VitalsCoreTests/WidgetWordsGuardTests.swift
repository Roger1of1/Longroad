import Foundation
import Testing

/// Source guard for the words over the drawn widget's moving picture and the finger's places there (25 December 2026, D-UI-25,
/// docs/handoffs/widget-animation.md). His clip is up to a hundred timer texts, and a view that held them (a mask, an opacity, a blend,
/// a control's label) made them flicker or drew a black box on Roger's phone. So the words are a view of their own beside the picture,
/// and nothing in it holds a clip. Reads the sources, so it runs on Linux too.
@Suite("Source: the words over the moving widget hold no part of its moving picture")
struct WidgetWordsGuardTests {

    private static func source(_ path: String) throws -> String {
        try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
    }

    /// The code of a file without its comments.
    private static func code(_ path: String) throws -> String {
        try source(path).split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
    }

    /// What draws him or his picture, by type.
    private static let picture: [String] = [
        "DrawnFigureClipView", "DrawnFigureCycleView", "DrawnFigureLightScene", "DrawnFigurePicture", "DrawnFigureArt", "SceneDrawnLightView",
        "SceneDrawnFigure", "SceneEntryView", "HomeSceneView", "SceneCanvasView", "DrawnFigureFirstFrame",
    ]
    /// What changes how a view under it is drawn.
    private static let effects: [String] = [
        ".mask", ".opacity(", ".blendMode(", ".drawingGroup(", ".compositingGroup(", ".blur(", ".luminanceToAlpha(", ".clipShape(",
        ".background(", ".shadow(", ".animation(", "withAnimation(",
    ]

    @Test("The words' view names nothing that draws him and puts no effect on what it draws")
    func theWordsHoldNoPicture() throws {
        let words: String = try Self.code("Widget/DrawnFigure/DrawnFigureWords.swift")
        for name in Self.picture { #expect(!words.contains(name), "\(name)") }
        for effect in Self.effects { #expect(!words.contains(effect), "\(effect)") }
        // What it is handed are words and numbers; a view handed in could be the picture.
        let handed: String = WidgetPlaceholderGuardTests.text(of: words, from: "struct DrawnFigureWords: View {", to: "enum Control {")
        #expect(handed.contains("let line: WidgetLine") && !handed.contains("ViewBuilder") && !handed.contains("AnyView"))
        // The widget people have takes the one constant's control; only the words test gives another.
        let widget: String = try Self.code("Widget/DrawnFigure/DrawnFigureWidget.swift")
        #expect(widget.contains("DrawnFigureEntryView(entry: entry)\n"))
        #expect(widget.contains("var control: DrawnFigureWords.Control = DrawnFigureWords.chosen"))
    }

    @Test("In the entry's view the words come after the picture in one stack, a sibling of it, and no effect wraps the two")
    func theWordsAreASibling() throws {
        let widget: String = try Self.source("Widget/DrawnFigure/DrawnFigureWidget.swift")
        let view: String = WidgetPlaceholderGuardTests.text(of: widget, from: "struct DrawnFigureEntryView: View {", to: "\n}\n")
        let stack: String = WidgetPlaceholderGuardTests.text(of: view, from: "        ZStack(alignment: .topLeading) {\n", to: "\n        }\n")
        let pictureAt = try #require(stack.range(of: "DrawnFigureLightScene("))
        let wordsAt = try #require(stack.range(of: "DrawnFigureWords("))
        #expect(pictureAt.lowerBound < wordsAt.lowerBound)
        // Their line in the stack is no deeper than its other children and their conditions.
        #expect(stack.contains("            if let line = scene.content.line {\n                DrawnFigureWords("))
        for effect in Self.effects { #expect(!view.contains(effect), "\(effect) on the entry's view") }
        #expect(view.components(separatedBy: "ZStack(").count == 2, "one stack")
    }

    @Test("The coast is plain pictures behind him: no effect on any, and only the backdrop's view is given one")
    func theCoastStandsBehindHim() throws {
        // Since 25 December 2026 (D-UI-27, docs/handoffs/coast-widget.md). The grass too, which on Home stands before his feet.
        let coast: String = try Self.code("Sources/SceneRendering/SceneDrawnLightCoast.swift")
        for effect in Self.effects { #expect(!coast.contains(effect), "\(effect)") }
        let light: String = try Self.code("Sources/SceneRendering/SceneDrawnLightView.swift")
        let backdrop: String = WidgetPlaceholderGuardTests.text(of: light, from: "if context.layers.contains(.backdrop) {", to: "\n                }\n")
        #expect(backdrop.contains("SceneDrawnLightBackdrop(") && backdrop.contains("coast: SceneDrawnLightCoast("))
        #expect(light.components(separatedBy: "SceneDrawnLightCoast(").count == 2, "made in one place")
        // The widget draws the picture as two views, his clip in the second.
        let widget: String = try Self.code("Widget/DrawnFigure/DrawnFigureWidget.swift")
        let behind: String = WidgetPlaceholderGuardTests.text(
            of: widget, from: "SceneDrawnLightView(parameters: parameters, context: backdrop, motion: motion)",
            to: "SceneDrawnLightView(parameters: parameters, context: figure, motion: motion)"
        )
        #expect(behind.contains(".environment(\\.sceneCoast, DrawnFigureCoast.coast)"))
        #expect(widget.components(separatedBy: "\\.sceneCoast").count == 2, "given in one place")
    }

    @Test("Both controls work through one intent in the widget's process, which opens nothing; where the words stand there is no control")
    func oneIntent() throws {
        let words: String = try Self.code("Widget/DrawnFigure/DrawnFigureWords.swift")
        #expect(words.components(separatedBy: "PictureWordsIntent(").count == 2, "made in one place")
        let standing: String = WidgetPlaceholderGuardTests.text(of: words, from: "private func standing(", to: "\n    }\n")
        #expect(!standing.isEmpty)
        for control in ["Toggle(", "Button(", "Link(", "TouchButton("] { #expect(!standing.contains(control), "\(control)") }
        let intent: String = try Self.code("Widget/Intents/PictureWordsIntent.swift")
        #expect(intent.contains("struct PictureWordsIntent: AppIntent"))
        #expect(!intent.contains("openAppWhenRun") && !intent.contains("OpenIntent") && !intent.contains("OpensIntent"))
    }
}

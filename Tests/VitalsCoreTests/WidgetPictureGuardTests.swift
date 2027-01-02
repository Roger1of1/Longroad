import Foundation
import Testing

/// Source guard for the drawn widget's moving picture (docs/handoffs/living-widget.md). What moves are timer texts, two hundred at most, and a
/// view that held them (a mask, an opacity, a blend, a control's label) made them flicker or drew a black box on Roger's phone. So nothing
/// wraps the lanes, the place where a finger finds him is a view of its own beside the picture, empty until he is touched, and no word stands
/// on it (26 December 2026, D-UI-31; until then this guard held the words of 25 December to the same rule). What the touch shows, him looking
/// at us, is held to the lanes' rule too. Reads the sources, so it runs on Linux too.
@Suite("Source: nothing holds the moving widget's picture, a finger's place is a sibling of it and empty before the touch, and no word stands on it")
struct WidgetPictureGuardTests {

    /// The code of a file without its comments.
    private static func code(_ path: String) throws -> String {
        try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
    }

    /// What draws him or his picture, by type.
    private static let picture: [String] = [
        "DrawnFigureMinuteView", "DrawnFigureStillView", "DrawnFigureLane", "DrawnFigureGlyph", "DrawnFigurePicture", "DrawnFigurePiece",
        "SceneDrawnLightView", "SceneDrawnFigure", "SceneEntryView", "HomeSceneView", "SceneCanvasView",
        "DrawnFilmLanes", "DrawnFilmGlyph", "DrawnFilmPicture", "SceneDrawnPerson", "SceneDrawnGround",
    ]
    /// What changes how a view under it is drawn.
    private static let effects: [String] = [
        ".mask", ".opacity(", ".blendMode(", ".drawingGroup(", ".compositingGroup(", ".blur(", ".luminanceToAlpha(", ".clipShape(",
        ".background(", ".shadow(", ".animation(", "withAnimation(",
    ]

    @Test("The lanes: each has its two shutters and nothing else, no effect holds them, and nothing of them animates")
    func nothingHoldsTheLanes() throws {
        let lanes: String = try Self.code("Widget/DrawnFigure/DrawnFigureMinuteView.swift")
        for effect in Self.effects where effect != ".mask" { #expect(!lanes.contains(effect), "\(effect)") }
        let lane: String = WidgetPlaceholderGuardTests.text(of: lanes, from: "private struct DrawnFigureLane: View {", to: "\n}\n")
        #expect(lane.components(separatedBy: ".mask {").count == 3 && lanes.components(separatedBy: ".mask {").count == 3)
        #expect(lanes.contains("transaction.animation = nil") && lanes.contains("transaction.disablesAnimations = true"))
        #expect(lanes.contains(".contentTransition(.identity)"))
    }

    @Test("The film's lanes: each has its two shutters and is cut at its own edge, no effect holds them, and nothing of them animates")
    func nothingHoldsTheFilmsLanes() throws {
        let view: String = try Self.code("Widget/DrawnFigure/DrawnFilmView.swift")
        for effect in Self.effects where effect != ".mask" { #expect(!view.contains(effect), "\(effect)") }
        let lanes: String = WidgetPlaceholderGuardTests.text(of: view, from: "struct DrawnFilmLanes: View {", to: "\n}\n")
        #expect(lanes.components(separatedBy: ".mask {").count == 3 && view.components(separatedBy: ".mask").count == 3)
        #expect(lanes.contains("transaction.animation = nil") && lanes.contains("transaction.disablesAnimations = true"))
        #expect(lanes.contains(".transition(.identity)") && !lanes.contains(".clipped("))
        let glyph: String = WidgetPlaceholderGuardTests.text(of: view, from: "struct DrawnFilmGlyph: View {", to: "\n}\n")
        #expect(glyph.contains(".contentTransition(.identity)") && glyph.components(separatedBy: ".clipped()").count == 2)
        // Nor does what lays them: his picture and the ground's layers, in the widget and in the scene.
        for path in ["Widget/DrawnFigure/DrawnFilmPicture.swift", "Sources/SceneRendering/SceneDrawnGround.swift"] {
            let code: String = try Self.code(path)
            for effect in Self.effects + [".clipped("] { #expect(!code.contains(effect), "\(path): \(effect)") }
        }
    }

    @Test("The touch's view is empty until a finger touches it: the one view it is handed, him looking at us, stands in the toggle's other state alone; it names nothing that draws him and puts no effect on what it draws")
    func theTouchIsEmptyBeforeOne() throws {
        let touch: String = try Self.code("Widget/DrawnFigure/DrawnFigureTouch.swift")
        for name in Self.picture { #expect(!touch.contains(name), "\(name)") }
        for effect in Self.effects { #expect(!touch.contains(effect), "\(effect)") }
        let handed: String = WidgetPlaceholderGuardTests.text(of: touch, from: "struct DrawnFigureTouch<Look: View>: View {", to: "var body: some View {")
        #expect(handed.components(separatedBy: "ViewBuilder").count == 2 && handed.contains("@ViewBuilder let look: Look") && !handed.contains("AnyView"))
        // Before a touch: two controls, each of the one area nobody sees.
        let body: String = WidgetPlaceholderGuardTests.text(of: touch, from: "    var body: some View {\n", to: "\n    }\n")
        for control in ["Button(intent: TouchHimIntent(widget, through: .button)) {", "Toggle(isOn: false, intent: TouchHimIntent(widget, through: .toggle)) {"] {
            #expect(body.contains("            \(control)\n                SceneTouchArea()\n            }\n"), "\(control)")
        }
        #expect(body.components(separatedBy: "SceneTouchArea()").count == 3)
        // The toggle's style draws that area, and what a touch shows in the other state alone; nothing is drawn instead of it before.
        #expect(body.contains(".toggleStyle(DrawnFigureTouchStyle { shown })"))
        let style: String = WidgetPlaceholderGuardTests.text(of: touch, from: "    func makeBody(configuration: Configuration) -> some View {\n", to: "\n    }\n")
        let lines: [String] = style.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        #expect(lines.dropLast().suffix(5) == [
            "ZStack(alignment: .topLeading) {", "configuration.label", "if configuration.isOn { shown }", "}", ".contentTransition(.identity)",
        ], "\(lines)")
        #expect(body.components(separatedBy: "shown").count == 2 && touch.components(separatedBy: "look\n").count == 2, "drawn once, after a touch")
        let shown: String = WidgetPlaceholderGuardTests.text(of: touch, from: "    private var shown: some View {\n", to: "\n    }\n")
        let shownLines: [String] = shown.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        let strokes: Int = try #require(shownLines.firstIndex(of: "if hasStrokes {"))
        #expect(shownLines[strokes - 1] == ".transition(.identity)", "it goes in one step: a fade is an opacity over live timers")
    }

    @Test("No control of the widget is drawn as nothing at all: a finger goes through one of Color.clear and opens the app, so what shows nothing is one step of white")
    func everyControlCanBeTouched() throws {
        for file in try RepositorySources.swiftFiles(in: ["Widget"]) {
            let code: String = try Self.code(file.path)
            #expect(!code.contains("Color.clear"), "\(file.path)")
        }
        let area: String = try Self.code("Sources/SceneRendering/SceneTouchArea.swift")
        #expect(area.contains("        Color.white.opacity(0.005)\n"))
        #expect(try Self.code("Widget/Views/HomeSceneView.swift").contains("Button(intent: ShowAgeLineIntent()) {\n                            SceneTouchArea()\n"))
    }

    @Test("What a touch shows holds the lanes' rule: each piece of the backdrop has its two shutters and nothing else, no effect holds a timer, nothing animates, and he and what covers him are drawn by the picture's own views")
    func theLookIsDrawnAsThePictureIs() throws {
        let looks: String = try Self.code("Widget/DrawnFigure/DrawnFigureLooksView.swift")
        for effect in Self.effects where effect != ".mask" { #expect(!looks.contains(effect), "\(effect)") }
        let piece: String = WidgetPlaceholderGuardTests.text(of: looks, from: "private struct DrawnFigurePiece<Backdrop: View>: View {", to: "\n}\n")
        #expect(piece.components(separatedBy: ".mask {").count == 3 && looks.components(separatedBy: ".mask").count == 3)
        // (The box round them stops every animation: `drawnFigureBox`, held above.)
        #expect(looks.components(separatedBy: ".drawnFigureBox(size)").count == 2)
        let widget: String = try Self.code("Widget/DrawnFigure/DrawnFigureWidget.swift")
        let look: String = WidgetPlaceholderGuardTests.text(of: widget, from: "private func look(_ picture: DrawnFigurePicture, size: CGSize)", to: "\n    }\n")
        #expect(look.contains("                backdrop(picture)\n") && look.contains("                figure(looking.motion)\n"))
        #expect(widget.components(separatedBy: "SceneDrawnLightView(").count == 3, "one way to draw what is behind him, one to draw him")
    }

    @Test("In the entry's view the touch comes after the picture in one stack, a sibling of it, and no effect wraps the two")
    func theTouchIsASibling() throws {
        let widget: String = try Self.code("Widget/DrawnFigure/DrawnFigureWidget.swift")
        let view: String = WidgetPlaceholderGuardTests.text(of: widget, from: "struct DrawnFigureEntryView: View {", to: "\n}\n")
        let stack: String = WidgetPlaceholderGuardTests.text(of: view, from: "        ZStack(alignment: .topLeading) {\n", to: "\n        }\n")
        let pictureAt = try #require(stack.range(of: "                scene(picture)\n"))
        let touchAt = try #require(stack.range(of: "                        touch(picture, size: proxy.size)\n"))
        #expect(pictureAt.lowerBound < touchAt.lowerBound)
        for effect in Self.effects { #expect(!view.contains(effect), "\(effect) on the entry's view") }
        // One stack for the picture and the touch, one for the picture's own two layers.
        #expect(view.components(separatedBy: "ZStack(").count == 3)
    }

    @Test("In the film's view too: the touch comes after the picture in one stack, a sibling of it, no effect wraps the two, and the coast is given to the backdrop's view alone")
    func theTouchIsTheFilmsSibling() throws {
        let code: String = try Self.code("Widget/DrawnFigure/DrawnFilmEntryView.swift")
        let view: String = WidgetPlaceholderGuardTests.text(of: code, from: "struct DrawnFilmEntryView: View {", to: "\n}\n")
        let stack: String = WidgetPlaceholderGuardTests.text(of: view, from: "                ZStack(alignment: .topLeading) {\n", to: "\n                }\n")
        let pictureAt = try #require(stack.range(of: "                    scene(picture, film, size: proxy.size)\n"))
        let touchAt = try #require(stack.range(of: "                        touch(picture, film, size: proxy.size)\n"))
        #expect(pictureAt.lowerBound < touchAt.lowerBound)
        for effect in Self.effects { #expect(!code.contains(effect), "\(effect) on the entry's view") }
        // One stack for the picture and the touch, one for the picture's own two layers.
        #expect(view.components(separatedBy: "ZStack(").count == 3 && !view.contains("TouchHimIntent"))
        // Two views draw the picture, his lanes in the second; what stands behind him, the ground too, is the first one's.
        let behind: String = WidgetPlaceholderGuardTests.text(
            of: view, from: "SceneDrawnLightView(parameters: parameters, context: context(.backdrop, film), people: [picture.person], ground: picture.ground)",
            to: "SceneDrawnLightView(parameters: parameters, context: context(.figure, film), people: [picture.person], ground: nil)"
        )
        #expect(behind.contains(".environment(\\.sceneCoast, coast)") && code.components(separatedBy: "\\.sceneCoast").count == 2)
        #expect(code.components(separatedBy: "SceneDrawnLightView(").count == 3)
    }

    @Test("No word stands on the drawn widget: the only texts in its files are his pictures and what VoiceOver says")
    func noWordIsDrawn() throws {
        let files = try RepositorySources.swiftFiles(in: ["Widget/DrawnFigure"])
        #expect(files.count == 16)
        for file in files {
            let texts: [String] = try Self.code(file.path).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.contains(/\b(Text|Label)\(/) }
            switch file.path {
            case "Widget/DrawnFigure/DrawnFigureMinuteView.swift", "Widget/DrawnFigure/DrawnFilmView.swift":
                #expect(texts == ["self.text = Text(date, style: .timer)", "self.text = Text(verbatim: text)"])
            case "Widget/DrawnFigure/DrawnFigureWidget.swift":
                #expect(!texts.isEmpty && texts.allSatisfy { $0 == ".accessibilityLabel(Text(verbatim: label(tester)))" }, "\(texts)")
            case "Widget/DrawnFigure/DrawnFilmEntryView.swift":
                let label = ".accessibilityLabel(Text(verbatim: label(film, "
                #expect(!texts.isEmpty && texts.allSatisfy { $0.hasPrefix(label) && $0.hasSuffix(", tester: tester)))") }, "\(texts)")
            default:
                #expect(texts.isEmpty, "\(file.path): \(texts)")
            }
        }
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
        // The widget draws the picture as two views, his lanes in the second.
        let widget: String = try Self.code("Widget/DrawnFigure/DrawnFigureWidget.swift")
        let behind: String = WidgetPlaceholderGuardTests.text(
            of: widget, from: "SceneDrawnLightView(parameters: parameters, context: context(.backdrop), motion: picture.motion)",
            to: "SceneDrawnLightView(parameters: entry.scene.content.parameters, context: context(.figure), motion: motion)"
        )
        #expect(behind.contains(".environment(\\.sceneCoast, coast)"))
        #expect(widget.components(separatedBy: "\\.sceneCoast").count == 2, "given in one place")
    }

    @Test("A touch works through one intent in the widget's process, which opens nothing and names no one's day")
    func oneIntent() throws {
        let widget: String = try Self.code("Widget/DrawnFigure/DrawnFigureWidget.swift")
        #expect(!widget.contains("TouchHimIntent"), "made where the controls are")
        let touch: String = try Self.code("Widget/DrawnFigure/DrawnFigureTouch.swift")
        #expect(touch.components(separatedBy: "TouchHimIntent(widget, through: ").count == 3, "the toggle's and the button's")
        #expect(touch.components(separatedBy: "Toggle(").count == 2 && touch.components(separatedBy: "Button(").count == 2, "two controls")
        for control in ["Link(", "widgetURL("] { #expect(!touch.contains(control), "\(control)") }
        let intent: String = try Self.code("Widget/Intents/TouchHimIntent.swift")
        #expect(intent.contains("struct TouchHimIntent: AppIntent"))
        #expect(!intent.contains("openAppWhenRun") && !intent.contains("OpenIntent") && !intent.contains("OpensIntent"))
        #expect(!intent.contains("SceneSnapshot") && !intent.contains("WidgetStoreAccess"), "the intent opens no store")
    }
}

import Foundation
import Testing

/// Source guard for the drawn widget's moving picture (docs/handoffs/widget-film-engine.md). What moves are timer texts, and a view that held them
/// (a mask, an opacity, a blend, a control's label) made them flicker or drew a black box on Roger's phone. So nothing wraps the lanes, the
/// place where a finger finds him is a view of its own beside the picture, empty until he is touched, and no word stands on it (26 December
/// 2026, D-UI-31; until then this guard held the words of 25 December to the same rule). Reads the sources, so it runs on Linux too.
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
        "DrawnFilmLanes", "DrawnFilmGlyph", "DrawnFilmPasser", "DrawnFilmPicture", "SceneDrawnPerson", "SceneDrawnGround",
        "SceneDrawnLightView", "SceneDrawnFigure", "SceneEntryView", "HomeSceneView", "SceneCanvasView",
    ]
    /// What changes how a view under it is drawn.
    private static let effects: [String] = [
        ".mask", ".opacity(", ".blendMode(", ".drawingGroup(", ".compositingGroup(", ".blur(", ".luminanceToAlpha(", ".clipShape(",
        ".background(", ".shadow(", ".animation(", "withAnimation(",
    ]

    @Test("The lanes: each has its two shutters and is cut at its own edge, no effect holds them, and nothing of them animates")
    func nothingHoldsTheLanes() throws {
        let view: String = try Self.code("Widget/DrawnFigure/DrawnFilmView.swift")
        for effect in Self.effects where effect != ".mask" { #expect(!view.contains(effect), "\(effect)") }
        let lanes: String = WidgetPlaceholderGuardTests.text(of: view, from: "struct DrawnFilmLanes: View {", to: "\n}\n")
        #expect(lanes.components(separatedBy: ".mask {").count == 3)
        // Somebody who is there for a while alone has a shutter or two over one picture and its pool of shadow, never over lanes.
        let passer: String = WidgetPlaceholderGuardTests.text(of: view, from: "struct DrawnFilmPasser: View {", to: "\n}\n")
        #expect(passer.components(separatedBy: ".mask(alignment: .topLeading) { square(").count == 4)
        #expect(view.components(separatedBy: ".mask").count == 6 && !passer.contains("DrawnFilmLane]") && !passer.contains("ForEach"))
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

    @Test("The touch's view is empty until a finger touches it, and then shows the pencil strokes alone, in the toggle's other state: it is handed no view, names nothing that draws him or counts, and puts no effect on what it draws")
    func theTouchIsEmptyBeforeOne() throws {
        let touch: String = try Self.code("Widget/DrawnFigure/DrawnFigureTouch.swift")
        // (What counts in there keeps the finger out: 29 December 2026.)
        for name in Self.picture + [".timer", "timerInterval", "AnyView"] { #expect(!touch.contains(name), "\(name)") }
        for effect in Self.effects { #expect(!touch.contains(effect), "\(effect)") }
        let handed: String = WidgetPlaceholderGuardTests.text(of: touch, from: "struct DrawnFigureTouch: View {", to: "var body: some View {")
        #expect(!handed.isEmpty && !handed.contains("ViewBuilder"))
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
        #expect(body.components(separatedBy: "shown").count == 2, "drawn once, after a touch")
        let shown: String = WidgetPlaceholderGuardTests.text(of: touch, from: "    private var shown: some View {\n", to: "\n    }\n")
        let shownLines: [String] = shown.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        #expect(shownLines.count == 6 && shownLines[1] == "if hasStrokes {" && shownLines[2].hasPrefix("SceneTouchStrokes("), "\(shownLines)")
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

    @Test("In the entry's view the touch comes after the picture in one stack, a sibling of it, no effect wraps the two, and the coast is given to the backdrop's view alone")
    func theTouchIsASibling() throws {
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
            of: view, from: "SceneDrawnLightView(parameters: parameters, context: context(.backdrop, film), people: picture.people, ground: picture.ground)",
            to: "SceneDrawnLightView(parameters: parameters, context: context(.figure, film), people: picture.people, ground: nil)"
        )
        #expect(behind.contains(".environment(\\.sceneCoast, coast)") && code.components(separatedBy: "\\.sceneCoast").count == 2)
        #expect(code.components(separatedBy: "SceneDrawnLightView(").count == 3)
    }

    @Test("No word stands on the drawn widget: the only texts in its files are his pictures and what VoiceOver says")
    func noWordIsDrawn() throws {
        let files = try RepositorySources.swiftFiles(in: ["Widget/DrawnFigure"])
        #expect(files.count == 12)
        for file in files {
            let texts: [String] = try Self.code(file.path).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.contains(/\b(Text|Label)\(/) }
            switch file.path {
            case "Widget/DrawnFigure/DrawnFilmView.swift":
                #expect(texts == ["self.text = Text(date, style: .timer)", "self.text = Text(verbatim: text)"])
            case "Widget/DrawnFigure/TextRates.swift":
                // The experiment of 2 January 2027: it is made of texts, and no build but the Internal one has it (`BuildVariantGuardTests`).
                #expect(!texts.isEmpty)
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
    }

    @Test("Where one entry takes over from another the system animates nothing of the people, of the ground under them or of their shadow")
    func nothingSlides() throws {
        // (WidgetKit moves what lies elsewhere in the next entry, and the next film's pictures are cut to another size: 1 January 2027.)
        let light: String = try Self.code("Sources/SceneRendering/SceneDrawnLightView.swift")
        let people: String = WidgetPlaceholderGuardTests.text(of: light, from: "if context.layers.contains(.figure) {", to: "\n                }\n")
        #expect(people.contains("ForEach(people) { person in") && people.contains("\n                    .changesAtOnce()\n                }\n"), "\(people)")
        #expect(light.contains("            ground.changesAtOnce()\n            pathShadow.changesAtOnce()\n"))
        let person: String = try Self.code("Sources/SceneRendering/SceneDrawnPerson.swift")
        #expect(person.contains("transaction.animation = nil") && person.contains("transaction.disablesAnimations = true"))
        for effect in Self.effects { #expect(!person.contains(effect), "\(effect)") }
    }

    @Test("A touch works through one intent in the widget's process, which opens nothing and names no one's day")
    func oneIntent() throws {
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

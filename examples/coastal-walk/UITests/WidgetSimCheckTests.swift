import CoreGraphics
import Foundation
import UIKit
import XCTest
// Adapted from Longroad's WidgetSimCheckTests at 8f60e44a. Only for a fresh simulator made by Run-Simulator.command.
#if targetEnvironment(simulator)
final class WidgetSimCheckTests: XCTestCase {

    static let widgets: [(name: String, tag: String)] = [
        ("A · 海岬灯塔", "control"),
        ("B · 海岬灯塔", "walk"),
    ]
    static let springboardIdentifier = "com.apple.springboard"
    static let timeout: TimeInterval = 10
    static let poll: TimeInterval = 0.25
    static let firstSeconds: TimeInterval = 6
    static let firstInterval: TimeInterval = 0.50

    struct Seen {
        let type: XCUIElement.ElementType
        let frame: CGRect
        let label: String
    }

    private var step = 0
    private var transcript: [String] = []

    @MainActor
    func testPlaceTheDrawnFigureWidgets() throws {
        let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
        try XCTSkipUnless(name.hasPrefix("RoadLab-"), "Run this test on a disposable RoadLab simulator.")
        continueAfterFailure = false
        defer { attachTranscript() }

        let app = XCUIApplication()
        app.launch()
        let launched: Bool = app.windows.firstMatch.waitForExistence(timeout: Self.timeout * 3)
        log(launched ? "launched the app" : "launched the app (no window seen within \(Int(Self.timeout * 3)) s)")
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: Self.springboardIdentifier)
        springboard.activate()
        guard waitUntil(Self.timeout, { self.find(springboard, labels: nil, types: [.icon]) != nil }) else {
            throw stop("no Home Screen icon after pressing home", springboard)
        }
        snap("home")
        let screen: CGRect = springboard.frame
        let image: UIImage = XCUIScreen.main.screenshot().image
        let pixelWidth: Int = Int(image.size.width * image.scale)
        let pixelHeight: Int = Int(image.size.height * image.scale)
        log("SCREEN \(Int(screen.width)) \(Int(screen.height)) \(image.scale) \(pixelWidth) \(pixelHeight)")

        for widget in Self.widgets {
            try enterEditMode(springboard)
            try openGallery(springboard)
            try addWidget(named: widget.name, tag: widget.tag, in: springboard)
        }
        leaveEditMode(springboard)
        let placed = waitUntil(Self.timeout * 2) {
            self.seen(springboard).filter { $0.label.contains("海岬灯塔") }.count >= 2
        }
        snap("placed")
        XCTAssertTrue(placed, "Both lighthouse widgets must expose their accessibility labels")
        // Preserve evidence for visual comparison. Placement alone does not prove motion.
        for index in 0..<16 {
            snap("compare-\(index)")
            Thread.sleep(forTimeInterval: 0.17)
        }
    }
    @MainActor
    private func enterEditMode(_ springboard: XCUIApplication) throws {
        if isEditing(springboard) {
            log("already in edit mode")
            return
        }
        let spots: [CGVector] = [CGVector(dx: 0.5, dy: 0.78), CGVector(dx: 0.5, dy: 0.6), CGVector(dx: 0.15, dy: 0.86)]
        let menuLabels: [String] = ["Edit Home Screen", "Edit home screen"]
        let menuTypes: [XCUIElement.ElementType] = [.button, .menuItem, .any]
        for spot in spots {
            springboard.coordinate(withNormalizedOffset: spot).press(forDuration: 2.0)
            var menu: Seen?
            waitUntil(3) {
                if self.isEditing(springboard) { return true }
                menu = self.find(springboard, labels: menuLabels, types: menuTypes)
                return menu != nil
            }
            if isEditing(springboard) {
                snap("edit-mode")
                log("edit mode after a long press at \(spot.dx), \(spot.dy)")
                return
            }
            if let menu {
                tap(menu, in: springboard)
                if waitUntil(3, { self.isEditing(springboard) }) {
                    snap("edit-mode")
                    log("edit mode through \"\(menu.label)\" after a long press at \(spot.dx), \(spot.dy)")
                    return
                }
            }
            springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.04)).tap()
            waitUntil(1.5) { self.find(springboard, labels: menuLabels, types: menuTypes) == nil }
        }
        if let icon = find(springboard, labels: nil, types: [.icon]) {
            press(icon, in: springboard, for: 1.5)
            var menu: Seen?
            waitUntil(3) {
                menu = self.find(springboard, labels: menuLabels, types: menuTypes)
                return menu != nil
            }
            if let menu {
                tap(menu, in: springboard)
                waitUntil(3) { self.isEditing(springboard) }
            }
        }
        guard isEditing(springboard) else {
            throw stop("the Home Screen did not enter edit mode (no Edit, Done or Add Widget button after long presses)", springboard)
        }
        snap("edit-mode")
        log("edit mode through an icon's menu")
    }

    @MainActor
    private func openGallery(_ springboard: XCUIApplication) throws {
        if let add = find(springboard, labels: ["Add Widget", "Add widget", "Add"], types: [.button]) {
            tap(add, in: springboard)
            log("tapped \"\(add.label)\"")
        } else if let edit = find(springboard, labels: ["Edit"], types: [.button]) {
            tap(edit, in: springboard)
            var item: Seen?
            waitUntil {
                item = self.find(springboard, labels: ["Add Widget", "Add widget"], types: [.button, .menuItem, .any])
                return item != nil
            }
            snap("edit-menu")
            guard let add = item else {
                throw stop("the Edit menu has no Add Widget item", springboard)
            }
            tap(add, in: springboard)
            log("tapped Edit, then \"\(add.label)\"")
        } else {
            throw stop("edit mode shows neither Edit nor Add Widget", springboard)
        }
        let search: XCUIElement = springboard.searchFields.firstMatch
        guard search.waitForExistence(timeout: Self.timeout) else {
            throw stop("the widget gallery opened no search field", springboard)
        }
        snap("gallery")
        let typed: String = (search.value as? String) ?? ""
        if typed.contains("Road Lab") {
            log("the gallery still searches for \"\(typed)\"")
        } else {
            search.tap()
            search.typeText("Road Lab")
            log("searched the gallery for Road Lab")
        }
        let resultTypes: [XCUIElement.ElementType] = [.cell, .button, .staticText, .other, .any]
        let searchBottom: CGFloat = search.frame.maxY
        var found: Seen?
        waitUntil(3) {
            found = self.find(springboard, labels: ["Road Lab"], types: resultTypes, excluding: .searchField, below: searchBottom)
            return found != nil
        }
        snap("gallery-search")
        if let result = found {
            tap(result, in: springboard)
        } else {
            let row = Seen(
                type: .other,
                frame: CGRect(x: springboard.frame.width * 0.3 - 1, y: search.frame.maxY + 56, width: 2, height: 2),
                label: "the first search result (by its place)"
            )
            log("no Road Lab in SpringBoard's tree: tapping the first result row at \(describe(row.frame))")
            tap(row, in: springboard)
        }
        let names: [String] = Self.widgets.map(\.name)
        let opened: Bool = waitUntil { self.find(springboard, labels: names, types: [.staticText, .any]) != nil }
        snap("gallery-longroad")
        log(opened ? "opened Road Lab's widgets" : "tapped Road Lab's row; none of its widgets' names shows yet")
    }

    @MainActor
    private func addWidget(named name: String, tag: String, in springboard: XCUIApplication) throws {
        let screen: CGRect = springboard.frame
        let centred: @MainActor () -> Bool = {
            guard let title = self.find(springboard, labels: [name], types: [.staticText, .any]) else { return false }
            return title.frame.midX > screen.width / 3 && title.frame.midX < screen.width * 2 / 3
        }
        var found: Bool = false
        for swipe in 0..<14 {
            if waitUntil(1.5, centred) {
                found = true
                log("\"\(name)\" on screen after \(swipe) swipe(s)")
                break
            }
            let from: XCUICoordinate = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.42))
            let to: XCUICoordinate = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.42))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        guard found else {
            throw stop("Road Lab's widgets have no page named \"\(name)\"", springboard)
        }
        if ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("RoadLab-medium-") == true {
            let from = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.42))
            let to = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.42))
            from.press(forDuration: 0.05, thenDragTo: to)
            Thread.sleep(forTimeInterval: 1)
            guard centred() else { throw stop("Could not reach the medium page", springboard) }
        }
        snap("widget-\(tag)")
        guard let add = find(springboard, labels: ["Add Widget", "Add widget"], types: [.button]) else {
            throw stop("the page of \"\(name)\" has no Add Widget button", springboard)
        }
        tap(add, in: springboard)
        filmFirstSeconds(tag: tag, in: springboard)
        if !waitUntil(Self.timeout, { self.find(springboard, labels: [name], types: [.staticText]) == nil }) {
            log("the page of \"\(name)\" still shows \(Int(Self.timeout)) s after Add Widget")
        }
        snap("added-\(tag)")
        log("added \"\(name)\"")
    }

    @MainActor
    private func filmFirstSeconds(tag: String, in springboard: XCUIApplication) {
        let tapped = Date()
        log("TAPPED \(tag) \(Int((tapped.timeIntervalSince1970 * 1000).rounded()))")
        var number = 0
        while Date().timeIntervalSince(tapped) < Self.firstSeconds {
            let before = Date()
            let screenshot: XCUIScreenshot = XCUIScreen.main.screenshot()
            let after = Date()
            let middle: TimeInterval = before.timeIntervalSince(tapped) + after.timeIntervalSince(before) / 2
            let milliseconds = Int((middle * 1000).rounded())
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = "widget_sim_first_\(tag)_\(number < 10 ? "0" : "")\(number)_\(milliseconds)ms"
            attachment.lifetime = .keepAlways
            add(attachment)
            log("FIRST \(tag) \(number) \(milliseconds)")
            number += 1
            let rest: TimeInterval = Self.firstInterval - Date().timeIntervalSince(before)
            if rest > 0 { Thread.sleep(forTimeInterval: rest) }
        }
        let icons: [Seen] = seen(springboard).filter { $0.type == .icon && $0.frame.width >= 100 && $0.frame.height >= 100 }
        let first: Seen? = icons.min { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
        if let first {
            log("FIRSTRECT \(tag) \(describe(first.frame))")
        } else {
            log("FIRSTRECT \(tag) unknown")
        }
    }

    @MainActor
    private func leaveEditMode(_ springboard: XCUIApplication) {
        if let done = find(springboard, labels: ["Done"], types: [.button]) {
            tap(done, in: springboard)
            log("tapped Done")
        } else {
            XCUIDevice.shared.press(.home)
            log("no Done button: pressed home to leave edit mode")
        }
        if !waitUntil(Self.timeout, { !self.isEditing(springboard) }) {
            log("the Home Screen still shows its edit buttons \(Int(Self.timeout)) s later")
        }
    }


    @MainActor
    @discardableResult
    private func waitUntil(_ timeout: TimeInterval = WidgetSimCheckTests.timeout, _ condition: @MainActor () -> Bool) -> Bool {
        let deadline: Date = Date().addingTimeInterval(timeout)
        while true {
            if condition() { return true }
            if Date() >= deadline { return false }
            Thread.sleep(forTimeInterval: Self.poll)
        }
    }
    @MainActor
    private func seen(_ springboard: XCUIApplication) -> [Seen] {
        let root: any XCUIElementSnapshot
        do {
            root = try springboard.snapshot()
        } catch {
            log("no snapshot of SpringBoard: \(error)")
            return []
        }
        var found: [Seen] = []
        var pending: [any XCUIElementSnapshot] = [root]
        while let next = pending.popLast() {
            found.append(Seen(type: next.elementType, frame: next.frame, label: next.label))
            pending.append(contentsOf: next.children.reversed())
        }
        return found
    }

    @MainActor
    private func find(
        _ springboard: XCUIApplication, labels: [String]?, types: [XCUIElement.ElementType],
        excluding: XCUIElement.ElementType? = nil, below: CGFloat? = nil
    ) -> Seen? {
        let screen: CGRect = springboard.frame
        let onScreen: [Seen] = seen(springboard).filter { element in
            let frame: CGRect = element.frame
            guard frame.width > 0, frame.height > 0, screen.contains(CGPoint(x: frame.midX, y: frame.midY)) else { return false }
            if let excluding, element.type == excluding { return false }
            if let below, frame.midY <= below { return false }
            return true
        }
        for type in types {
            let ofType: [Seen] = type == .any ? onScreen : onScreen.filter { $0.type == type }
            guard let labels else {
                if let first = ofType.first { return first }
                continue
            }
            for label in labels {
                if let match = ofType.first(where: { $0.label.trimmingCharacters(in: .whitespaces) == label }) { return match }
            }
        }
        return nil
    }

    @MainActor
    private func isEditing(_ springboard: XCUIApplication) -> Bool {
        find(springboard, labels: ["Done", "Edit", "Add Widget", "Add widget"], types: [.button]) != nil
    }

    @MainActor
    private func centre(of element: Seen, in springboard: XCUIApplication) -> XCUICoordinate {
        let origin: XCUICoordinate = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        return origin.withOffset(CGVector(dx: element.frame.midX, dy: element.frame.midY))
    }

    @MainActor
    private func tap(_ element: Seen, in springboard: XCUIApplication) {
        centre(of: element, in: springboard).tap()
    }

    @MainActor
    private func press(_ element: Seen, in springboard: XCUIApplication, for duration: TimeInterval) {
        centre(of: element, in: springboard).press(forDuration: duration)
    }


    private func describe(_ frame: CGRect) -> String {
        "\(Int(frame.minX)) \(Int(frame.minY)) \(Int(frame.width)) \(Int(frame.height))"
    }

    private func log(_ message: String) {
        let line: String = "[widget-sim] \(message)"
        print(line)
        transcript.append(line)
    }

    @MainActor
    private func snap(_ name: String) {
        step += 1
        let number: String = step < 10 ? "0\(step)" : "\(step)"
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "widget_sim_\(number)_\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        log("step \(number): \(name)")
    }

    @MainActor
    private func stop(_ message: String, _ springboard: XCUIApplication) -> Error {
        snap("failed")
        let labels: [String] = seen(springboard).filter { !$0.label.isEmpty }.prefix(80).map { "\($0.type.rawValue):\($0.label)" }
        log("FAILED \(message); labels seen (type:label): \(labels.joined(separator: " | "))")
        XCTFail("widget-sim: \(message)")
        return WidgetSimCheckError(message: message)
    }

    private func attachTranscript() {
        let attachment = XCTAttachment(string: transcript.joined(separator: "\n"))
        attachment.name = "widget_sim_log"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

struct WidgetSimCheckError: Error {
    let message: String
}
#endif

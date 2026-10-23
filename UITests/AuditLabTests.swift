import CoreGraphics
import Foundation
import XCTest

/// Diagnostic lab for the accessibility audit's "Text clipped" check (DEBUG `-DVScreen auditLab`, `App/Debug/AuditLabScreen.swift`).
/// On the Field Notebook screens the audit reports captions as "may be clipped at larger Dynamic Type sizes" that no screenshot shows
/// cut. The lab screen draws one of them in ten layouts and fonts, each at the same three sub-point vertical phases (a paired,
/// repeated measurement, see `AuditLabScreen`); this test runs only that check on it, in English, so one Mac round tells whether
/// layout, font or position triggers it.
///
/// It reports and never judges: stdout lines prefixed `[audit-lab]` (the device and how many probes are on screen; one line per issue
/// with the probe it hit, the element's label and its exact frame; one tally per variant with every probe's width and top edge,
/// flagged ones starred; a closing `done: N issues`), the same lines as the attachment `audit_lab`. `tools/mac-close-out.sh` copies the
/// lines into the result commit message. The test fails only when the lab screen does not open; an issue, or an audit that cannot
/// run, is data.
final class AuditLabTests: XCTestCase {

    @MainActor
    func testTextClippedLab() {
        let app = AppLaunch.launch(LaunchScenario(.fresh, language: "en", screen: "auditLab"))
        defer { app.terminate() }
        let screen = AppLaunch.element(AccessibilityID.AuditLab.screen, in: app)
        guard screen.waitForExistence(timeout: AppLaunch.timeout) else {
            XCTFail("Audit lab did not open: \(AccessibilityID.AuditLab.screen)")
            return
        }
        AppLaunch.settle()

        let window: CGRect = app.frame
        let probes: [LabProbe] = Self.probes(in: app)
        let offScreen: Int = probes.filter { !window.contains($0.frame) }.count
        var lines: [String] = [
            "device \(Self.number(window.width))×\(Self.number(window.height)) pt; \(probes.count) probes, \(offScreen) not fully on screen"
        ]
        var flagged: Set<String> = []
        var issueCount = 0
        var auditError: String?
        do {
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                issueCount += 1
                let probe: LabProbe? = Self.probe(hitBy: issue, among: probes)
                if let probe { flagged.insert(probe.identifier) }
                lines.append(Self.describe(issue, probe: probe))
                return true
            }
        } catch {
            auditError = String(describing: error)
        }
        lines += Self.tallies(of: probes, flagged: flagged)
        var closing = "done: \(issueCount) issues"
        if let auditError { closing += "; the audit did not run: " + auditError.replacingOccurrences(of: "\n", with: " ") }
        lines.append(closing)

        let report: String = lines.map { Self.prefix + " " + $0 }.joined(separator: "\n")
        print(report)
        let attachment = XCTAttachment(string: report)
        attachment.name = "audit_lab"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - Private

    /// What every reported line starts with (the close-out script greps for it).
    private static let prefix = "[audit-lab]"

    /// A probe text on the lab screen: `lab.<variant>.<n>`.
    private struct LabProbe {
        let identifier: String
        let variant: String
        let index: String
        let frame: CGRect
    }

    /// All probes, in the order the accessibility tree lists them (top to bottom).
    @MainActor
    private static func probes(in app: XCUIApplication) -> [LabProbe] {
        let predicate = NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.AuditLab.probePrefix)
        let elements: [XCUIElement] = app.descendants(matching: .any).matching(predicate).allElementsBoundByIndex
        var probes: [LabProbe] = []
        for element in elements {
            let identifier: String = element.identifier
            let parts: [String] = identifier.components(separatedBy: ".")
            guard parts.count == 3, !probes.contains(where: { $0.identifier == identifier }) else { continue }
            probes.append(LabProbe(identifier: identifier, variant: parts[1], index: parts[2], frame: element.frame))
        }
        return probes
    }

    /// The probe an issue is about: by identifier, else by frame (an element the audit names without our identifier).
    @MainActor
    private static func probe(hitBy issue: XCUIAccessibilityAuditIssue, among probes: [LabProbe]) -> LabProbe? {
        guard let element = issue.element else { return nil }
        let identifier: String = element.identifier
        if let named = probes.first(where: { $0.identifier == identifier }) { return named }
        let frame: CGRect = element.frame
        return probes.first { abs($0.frame.minX - frame.minX) < 1 && abs($0.frame.minY - frame.minY) < 1 }
    }

    /// One issue: the probe it hit (or `-`), the element's identifier, label and exact frame, the audit's own words.
    @MainActor
    private static func describe(_ issue: XCUIAccessibilityAuditIssue, probe: LabProbe?) -> String {
        var line = "issue " + (probe?.identifier ?? "-") + " | "
        if let element = issue.element {
            line += "id=\(element.identifier) label=\"\(element.label)\" frame=" + rectangle(element.frame)
        } else {
            line += "(no element)"
        }
        let detail: String = issue.detailedDescription.replacingOccurrences(of: "\n", with: " ")
        return line + " | " + issue.compactDescription + " | " + detail
    }

    /// One line per variant, in identifier order: how many probes were flagged, and each probe's width and top edge
    /// (`phase:width@y`, flagged ones starred), so a flag can be told apart by layout (across variants) and by position (across the
    /// phases of one variant).
    private static func tallies(of probes: [LabProbe], flagged: Set<String>) -> [String] {
        let variants: [String] = Array(Set(probes.map(\.variant))).sorted()
        return variants.map { (variant: String) -> String in
            let members: [LabProbe] = probes.filter { $0.variant == variant }.sorted { $0.index < $1.index }
            let hits: Int = members.filter { flagged.contains($0.identifier) }.count
            let probeFrames: [String] = members.map { (member: LabProbe) -> String in
                let star: String = flagged.contains(member.identifier) ? "*" : ""
                return member.index + ":" + number(member.frame.width) + "@" + number(member.frame.minY) + star
            }
            return "\(variant): \(hits)/\(members.count) flagged (width@y \(probeFrames.joined(separator: " ")))"
        }
    }

    /// `(x,y w×h)` with two decimals: the frames are pixel aligned, so the fractions show how the widths were rounded.
    private static func rectangle(_ frame: CGRect) -> String {
        "(\(number(frame.minX)),\(number(frame.minY)) \(number(frame.width))×\(number(frame.height)))"
    }

    private static func number(_ value: CGFloat) -> String {
        String(format: "%.2f", Double(value))
    }
}

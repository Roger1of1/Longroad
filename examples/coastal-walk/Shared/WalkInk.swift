// Longroad widget experiment. Timer layout adapted from the owner's Longroad source at 8f60e44a.
// Widget/DrawnFigure/DrawnFigureLoopView.swift and Sources/WidgetCore/DrawnFigureLoops.swift.
import Foundation
import SwiftUI
import UIKit

private enum DrawnFigureSequenceLanes {
    public static func reference(for date: Date) -> Date {
        let day: Double = (date.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400
        return Date(timeIntervalSince1970: day - 60)
    }
    public static func dates(lane: Int, fps: Int, reference: Date) -> (picture: Date, opens: Date, closes: Date) {
        let step: Double = 1 / Double(fps)
        let i = Double(lane)
        return (
            reference.addingTimeInterval(i * step), reference.addingTimeInterval((i - 1) * step),
            reference.addingTimeInterval((i + 1) * step - 1)
        )
    }
}

@MainActor
enum LRInk {
    static let pulse = "LRShorePulse-Regular"
    static let names = (0..<20).map { "LRShoreWalk\($0)-Regular" }
    static let ready: Bool = (names + [pulse]).allSatisfy { name in
        UIFont(name: name, size: 12)?.fontName == name
    }
}

struct LRSceneryWalk: View {
    let date: Date
    let size: CGSize

    var body: some View {
        let reference = DrawnFigureSequenceLanes.reference(for: date)
        ZStack {
            ForEach(0..<20, id: \.self) { lane in
                DrawnFigureLane(
                    font: LRInk.names[lane], shutterFont: LRInk.pulse,
                    dates: DrawnFigureSequenceLanes.dates(lane: lane, fps: 10, reference: reference),
                    width: size.width, height: size.height
                )
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .drawnFigureTimersHeldStill()
        .accessibilityHidden(true)
    }
}

extension View {
    func drawnFigureTimersHeldStill() -> some View {
        self
            .transaction { transaction in
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
            .transition(.identity)
    }
}

private struct DrawnFigureLane: View {
    let font: String
    let shutterFont: String
    let dates: (picture: Date, opens: Date, closes: Date)
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        DrawnFigureGlyph(date: dates.picture, font: font, width: width, height: height)
            .mask {
                DrawnFigureGlyph(date: dates.opens, font: shutterFont, width: width, height: height)
                    .foregroundStyle(Color.white)
            }
            .mask {
                DrawnFigureGlyph(date: dates.closes, font: shutterFont, width: width, height: height)
                    .foregroundStyle(Color.white)
            }
    }
}

private struct DrawnFigureGlyph: View {
    let text: Text
    let font: String
    let width: CGFloat
    let height: CGFloat

    init(date: Date, font: String, width: CGFloat, height: CGFloat) {
        self.text = Text(date, style: .timer)
        self.font = font
        self.width = width
        self.height = height
    }

    init(text: String, font: String, width: CGFloat, height: CGFloat) {
        self.text = Text(verbatim: text)
        self.font = font
        self.width = width
        self.height = height
    }

    var body: some View {
        let span: CGFloat = max(width, height) * 9
        text
            .font(.custom(font, fixedSize: height))
            .contentTransition(.identity)
            .multilineTextAlignment(.trailing)
            .frame(width: span, height: height, alignment: .trailing)
            .offset(x: (width - span) / 2)
            .frame(width: width, height: height)
            .clipped()
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .environment(\.layoutDirection, .leftToRight)
            .environment(\.legibilityWeight, .regular)
            .accessibilityHidden(true)
    }
}

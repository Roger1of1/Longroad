import SwiftUI

/// Centers the timer's last seconds-pair ligature in a square image slot.
struct RunnerGlyph: View {
    let date: Date
    let fontName: String
    let edge: CGFloat

    var body: some View {
        Text(date, style: .timer)
            .font(.custom(fontName, fixedSize: edge))
            .multilineTextAlignment(.trailing)
            .frame(width: edge * 9, height: edge, alignment: .trailing)
            .offset(x: -edge * 4)
            .frame(width: edge, height: edge)
            .clipped()
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
    }
}

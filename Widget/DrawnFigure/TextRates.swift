#if LONGROAD_MOTION_TEST
import Foundation
import SwiftUI

/// Eight texts that change by themselves, a line each, in the place of the picture (2 January 2027; Roger: "我以为会完全丝滑仿真像真的动漫一样"). How often does
/// the system draw such a text on a Home Screen? The film's engine knows only the timer, which changes once a second, so ten pictures a second take twenty of them,
/// each behind two shutters. Since iOS 18 a text can count hundredths of a second (`SystemFormatStyle.Stopwatch`; `TimeDataSource` is for "widgets, Live
/// Activities" too, says Apple); how often it is drawn there Apple does not say. Were it thirty times a second, one text whose font reads the hundredths would be
/// the whole film (docs/plans/2027-01-02-smooth-motion.md).
///
/// The pick `try.rates` (`DrawnFilmPick.rates`), in the Internal build alone. The simulator's check films it and says how many different pictures a second each line
/// shows; nothing fails by it. `RATES` in tools/widget-sim-check/recording.py names the same lines in this order (tests/test_names.py counts them).
struct TextRates: View {
    let date: Date
    let size: CGSize

    /// A font of the film's in which a timer is nothing but a square in every even second (tools/widget-film/fonts.py, `shutters`). What stands before a colon is
    /// blank in it, if the font is given the digits and the colon together: where the squares stand says whether it is.
    private static let squares = "LRFilmShutter-Regular"
    private static let lines: CGFloat = 8

    var body: some View {
        let high: CGFloat = size.height / Self.lines
        let digits: Font = .system(size: high * 0.6, design: .monospaced)
        let letters: Font = .custom(Self.squares, fixedSize: high * 0.5)
        VStack(alignment: .leading, spacing: 0) {
            line(stopwatch, digits, high)
            line(stopwatchInThirtieths, digits, high)
            line(stopwatchInTenths, digits, high)
            line(duration, digits, high)
            line(stopwatch, letters, high)
            line(duration, letters, high)
            line(tenTimers, .custom(Self.squares, fixedSize: size.width / 24), high)
            line(Text(long, style: .timer), letters, high)
        }
        // (Never black: a black letter in the film's place is a timer without its font, and the check looks for it.)
        .foregroundStyle(Color(red: 0, green: 0.2, blue: 0.8))
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(Color.white)
        .environment(\.locale, Locale(identifier: "en_US_POSIX"))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func line(_ text: Text, _ font: Font, _ high: CGFloat) -> some View {
        text
            .font(font)
            .lineLimit(1)
            .contentTransition(.identity)
            .multilineTextAlignment(.leading)
            .frame(width: size.width - 16, height: high, alignment: .leading)
            .clipped()
            .padding(.leading, 16)
    }

    /// "412:07:38.46", its fields marked as such by the format.
    private var stopwatch: Text {
        Text(.currentDate, format: .stopwatch(startingAt: long))
    }

    /// The same, asked for no oftener than a phone's film is: "412:07:38.43" and ".46". An open copy of SwiftUI (OpenSwiftUI, 6.5.4) knows three paces for a
    /// text: a minute, a second, and a thirtieth of a second for everything finer; and it adds up to a thirtieth at random to what it shows, so that the last
    /// digits look busy. Whether Apple's does, and whether it still does when the steps are thirtieths themselves, one can read off the digits on the sheet.
    private var stopwatchInThirtieths: Text {
        Text(.currentDate, format: .stopwatch(startingAt: long, maxPrecision: .seconds(1.0 / 30)))
    }

    /// "412:07:38.4"
    private var stopwatchInTenths: Text {
        Text(.currentDate, format: .stopwatch(startingAt: long, maxPrecision: .milliseconds(100)))
    }

    /// "412:07:38.46", a plain string.
    private var duration: Text {
        let pattern: Duration.TimeFormatStyle.Pattern = .hourMinuteSecond(padHourToLength: 3, fractionalSecondsLength: 2)
        return Text(.durationOffset(to: long), format: .time(pattern: pattern))
    }

    /// Ten timers in one text, each a tenth of a second after the one before.
    private var tenTimers: Text {
        var words = LocalizedStringKey.StringInterpolation(literalCapacity: 0, interpolationCount: 10)
        for tenth in 0..<10 {
            let begins: Date = short.addingTimeInterval(TimeInterval(tenth) / 10)
            words.appendInterpolation(begins, style: .timer)
        }
        return Text(LocalizedStringKey(stringInterpolation: words))
    }

    private var second: Date { Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down)) }
    /// Three digits of hours, by which a font tells one film from another (`DrawnFilmPlace`).
    private var long: Date { second.addingTimeInterval(-412 * 3600) }
    /// Two digits of minutes and none of hours.
    private var short: Date { second.addingTimeInterval(-17 * 60) }
}
#endif

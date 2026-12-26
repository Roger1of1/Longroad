import AppPresentation
import Foundation
import Testing

/// A catalogue line's places are filled in the order the words ask for (D-UI-25).
struct CatalogLineTests {

    private func filled(_ pattern: String, _ values: CatalogLine.Value...) -> String {
        CatalogLine.filled(pattern, with: values) { value in
            switch value {
            case .time: "TIME"
            case .count(let count): "\(count)"
            case .length(let parts): "\(parts.hours):\(parts.minutes)"
            }
        }
    }

    @Test("Places take the values in turn, a numbered place its own")
    func places() {
        #expect(filled("until about %@", .time(.distantPast)) == "until about TIME")
        #expect(filled("%1$lldh %2$lldm", .count(5), .count(3)) == "5h 3m", "a letter right after a number belongs to the words")
        #expect(filled("%2$@ before %1$@", .count(1), .count(2)) == "2 before 1")
        #expect(filled("%1$lld-%1$lld", .count(7)) == "7-7")
        let nights = [DurationParts(hours: 5, minutes: 50), DurationParts(hours: 7, minutes: 36)]
        #expect(filled("睡了 %1$@，平常 %2$@", .length(nights[0]), .length(nights[1])) == "睡了 5:50，平常 7:36")
    }

    @Test("A percent sign stays one, and a place without a value stays visible")
    func leftovers() {
        #expect(filled("62%% of it") == "62% of it")
        #expect(filled("100% sure", .count(1)) == "100% sure")
        #expect(filled("%@ and %@", .count(1)) == "1 and %@")
        #expect(filled("%3$@", .count(1)) == "%3$@")
        #expect(filled("plain") == "plain")
        #expect(filled("ends with %") == "ends with %")
    }
}

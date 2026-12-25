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
            case .minutes(let minutes): "0\(minutes)"
            case .line(let line): "<\(line.key)>"
            }
        }
    }

    @Test("Places take the values in turn, a numbered place its own")
    func places() {
        #expect(filled("until about %@", .time(.distantPast)) == "until about TIME")
        #expect(filled("%lld h %@", .count(5), .minutes(3)) == "5 h 03")
        #expect(filled("%2$@ before %1$@", .count(1), .count(2)) == "2 before 1")
        #expect(filled("%1$lld-%1$lld", .count(7)) == "7-7")
        #expect(filled("睡了 %1$@，平常 %2$@", .line(CatalogLine("a")), .line(CatalogLine("b"))) == "睡了 <a>，平常 <b>")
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

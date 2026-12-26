import Foundation
import Testing
@testable import AppPresentation

/// The labels under the Steps page's bar (`BarLabelFit`): "0", where the day is heading, the goal.
@Suite("Labels under a bar")
struct BarLabelFitTests {
    private static let width: Double = 298
    private static let gap: Double = 8

    private static func placed(_ shares: [Double], _ widths: [Double]) -> [Double]? {
        BarLabelFit.leading(shares: shares, widths: widths, width: width, gap: gap)
    }

    @Test("With room each stands centred on its mark, the first and the last inside the bar's ends")
    func centred() throws {
        let places = try #require(Self.placed([0, 0.5, 1], [8, 60, 32]))
        #expect(places[0] == 0)
        #expect(abs(places[1] - (149 - 30)) < 1e-9)
        #expect(abs(places[2] - (298 - 32)) < 1e-9)
    }

    @Test("A day heading close to its goal, or for little more than nothing: the middle label gives way and none touch")
    func givesWay() throws {
        for share in stride(from: 0.0, through: 1.0, by: 0.01) {
            let widths: [Double] = [8, 62, 32]
            let places = try #require(Self.placed([0, share, 1], widths))
            #expect(places[0] >= 0 && places[2] + widths[2] <= Self.width + 1e-9)
            for index in 1..<3 {
                #expect(places[index] - (places[index - 1] + widths[index - 1]) >= Self.gap - 1e-9, "\(share)")
            }
        }
    }

    @Test("Heading past the goal: the goal's label is the middle one, and the same holds")
    func pastTheGoal() throws {
        let places = try #require(Self.placed([0, 0.96, 1], [8, 32, 62]))
        #expect(abs(places[2] - (298 - 62)) < 1e-9)
        #expect(abs(places[1] - (298 - 62 - 8 - 32)) < 1e-9)
    }

    @Test("Too wide for one line at a large text size: no line at all")
    func tooWide() {
        #expect(Self.placed([0, 0.5, 1], [30, 190, 100]) == nil)
        #expect(Self.placed([0, 1], [8, 32]) != nil)
    }
}

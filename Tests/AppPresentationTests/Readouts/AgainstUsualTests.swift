import AppPresentation
import Testing

/// A day's number beside the usual one (the page You today; D-UI-25, 25 December 2026).
struct AgainstUsualTests {

    @Test("Both numbers or neither; the usual is rounded as its sentence says it, the day's own is a count")
    func pairs() {
        #expect(AgainstUsual.make(value: 58.4, usual: 53.6, roundedTo: 1) == AgainstUsual(value: 58, usual: 54))
        #expect(AgainstUsual.make(value: 4_208, usual: 7_940, roundedTo: 100) == AgainstUsual(value: 4_208, usual: 7_900))
        #expect(AgainstUsual.make(value: nil, usual: 54, roundedTo: 1) == nil && AgainstUsual.make(value: 58, usual: nil, roundedTo: 1) == nil)
        #expect(AgainstUsual.make(value: .nan, usual: 54, roundedTo: 1) == nil && AgainstUsual.make(value: 58, usual: .infinity, roundedTo: 1) == nil)
        #expect(AgainstUsual.make(value: 0, usual: 7_900, roundedTo: 100) == AgainstUsual(value: 0, usual: 7_900), "a day in bed is a day")
        #expect(AgainstUsual.make(value: 58, usual: 0, roundedTo: 1) == nil)
    }
}

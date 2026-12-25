import Foundation
import Testing
@testable import VitalsCore

/// What the day's line asks for, as the scene stores it (`DayAdvice`; D-UI-25): the stored names never change meaning.
@Suite("The day's advice, without its wording")
struct DayAdviceTests {

    private static let encoded: [(DayAdvice, String)] = [
        (.walk(minutes: 25), #"{"amount":25,"kind":"walk"}"#),
        (.bedtime(minuteOfDay: 1_365), #"{"amount":1365,"kind":"bedtime"}"#),
        (.earlierNight(minutes: 40), #"{"amount":40,"kind":"earlierNight"}"#),
        (.easyDay, #"{"kind":"easyDay"}"#),
        (.carryOn, #"{"kind":"carryOn"}"#),
        (.outdoorCardio, #"{"kind":"outdoorCardio"}"#),
    ]

    @Test("Every kind is stored by its name, with its amount where it has one, and comes back as it was")
    func storedByName() throws {
        for (advice, json) in Self.encoded {
            let data: Data = try CanonicalJSON.encode(advice)
            #expect(String(decoding: data, as: UTF8.self) == json)
            #expect(try CanonicalJSON.decode(DayAdvice.self, from: data) == advice)
        }
    }

    @Test("A kind that needs an amount does not come back without one, and an unknown name is refused")
    func refusesWhatItCannotRead() {
        for json in [#"{"kind":"walk"}"#, #"{"kind":"bedtime"}"#, #"{"kind":"nap"}"#, "{}"] {
            #expect(throws: DecodingError.self, "\(json)") {
                try CanonicalJSON.decode(DayAdvice.self, from: Data(json.utf8))
            }
        }
    }
}

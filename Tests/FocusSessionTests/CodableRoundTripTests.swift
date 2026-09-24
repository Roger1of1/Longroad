import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("Codable / Hashable 往返")
struct CodableRoundTripTests {
    func roundTrip<T: Codable & Equatable>(_ value: T) throws -> T {
        let data = try JSONEncoder().encode(value)
        return try JSONDecoder().decode(T.self, from: data)
    }

    @Test("状态与内容 Codable/Hashable 往返")
    func stateAndContent() throws {
        var state = FocusFixture.reading(tier: .care)
        FocusSessionMachine.end(&state, at: FocusFixture.at(95), reason: .user)
        state.selfRating = SelfRating(rawValue: 3)
        state.experimentArm = "walk10-gap25"
        state.cost = FocusCost(elevationBPM: 7.5, slopePer10Min: 1.25, recoveryMinutes: nil, seatedMinutes: 85, hrCoverage: 0.75)
        let decodedState = try roundTrip(state)
        #expect(decodedState == state)
        #expect(decodedState.hashValue == state.hashValue)

        let content = LiveActivityContentBuilder.content(for: state, at: FocusFixture.at(95), cost: state.cost, upcomingWeather: [UpcomingWeather(at: FocusFixture.at(120), weather: "rain")], language: .zhHans)
        let decodedContent = try roundTrip(content)
        #expect(decodedContent == content)
        #expect(decodedContent.hashValue == content.hashValue)
        #expect(Set([content, decodedContent]).count == 1)

        // 进行中的内容（带 current / next / staleDate）也往返。
        let active = LiveActivityContentBuilder.content(for: FocusFixture.reading(), at: FocusFixture.at(52), cost: nil, upcomingWeather: [], language: .zhHans)
        #expect(try roundTrip(active) == active)
    }

    @Test("事件、副作用与归约结果往返")
    func eventsAndEffects() throws {
        let rating = try #require(SelfRating(rawValue: 5))
        let events: [FocusEvent] = [
            .start(kind: .reading, at: FocusFixture.start, statusTier: nil, rhythms: [Rhythm.standard(for: nil)], id: FocusFixture.id, experimentTag: nil),
            .start(
                kind: .reading, at: FocusFixture.start, statusTier: .care,
                rhythms: [FocusConstants.Rhythms.go, FocusConstants.Rhythms.recover], id: FocusFixture.id, experimentTag: "rhythm-2x2-v1"
            ),
            .tick(at: FocusFixture.at(1)),
            .userEnd(at: FocusFixture.at(2)),
            .exerciseEnded(at: FocusFixture.at(3)),
            .costComputed(FocusCost(elevationBPM: nil, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 0, hrCoverage: 0), at: FocusFixture.at(4)),
            .rate(rating, at: FocusFixture.at(5)),
        ]
        #expect(try roundTrip(events) == events)

        let transition = FocusSessionMachine.reduce(FocusFixture.reading(), event: .userEnd(at: FocusFixture.at(95)), language: .zhHans)
        let decoded = try roundTrip(transition)
        #expect(decoded == transition)
        #expect(Set(decoded.effects) == Set(transition.effects))
        let entry = FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.start, payload: .rated(rating))
        #expect(try roundTrip(entry) == entry)
        #expect(entry.kind == "selfRating")
    }

    @Test("坏 payload：Segment 终点早于起点抛错")
    func segmentDecodingValidates() throws {
        let good = Segment(kind: .reading, start: FocusFixture.start, end: FocusFixture.at(10))
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(good)) as? [String: Any])
        object["end"] = (object["start"] as? Double).map { $0 - 60 }
        let bad = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder().decode(Segment.self, from: bad)
        }
    }
}

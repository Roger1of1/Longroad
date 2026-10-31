import Foundation
import Testing
@testable import CalibrationTrial

/// SHA-256 and the allocation, the generator and the bootstraps, the calendar helpers and the number formatting.
@Suite("CalibrationTrial primitives: allocation, random stream, bootstraps, calendar, text")
struct TrialPrimitivesTests {

    static func hex(_ bytes: [UInt8]) -> String {
        bytes.map { byte in
            let digits = Array("0123456789abcdef")
            return String([digits[Int(byte >> 4)], digits[Int(byte & 15)]])
        }.joined()
    }

    @Test("SHA-256 matches the FIPS 180-4 test vectors (empty, abc, two blocks, a million a's)")
    func sha256Vectors() {
        #expect(Self.hex(SHA256.hash([])) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(Self.hex(SHA256.hash(Array("abc".utf8))) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        #expect(
            Self.hex(SHA256.hash(Array("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)))
                == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        )
        #expect(
            Self.hex(SHA256.hash([UInt8](repeating: UInt8(ascii: "a"), count: 1_000_000)))
                == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0"
        )
    }

    @Test("Allocation: SHA-256(seed ‖ studyID) first byte mod 3; about two thirds development; hex seeds parse")
    func allocation() throws {
        let seed = try #require(TrialAllocation.bytes(hex: "00FFa0"))
        #expect(seed == [0x00, 0xFF, 0xA0])
        #expect(TrialAllocation.bytes(hex: "abc") == nil && TrialAllocation.bytes(hex: "zz") == nil && TrialAllocation.bytes(hex: "") == nil)
        // The rule by hand for one id.
        let digest = SHA256.hash(seed + Array("P-7".utf8))
        let expected: TrialAllocation.Arm = digest[0] % 3 == 2 ? .heldOut : .development
        #expect(TrialAllocation.arm(seed: seed, studyID: "P-7") == expected)
        let arms = (0..<3_000).map { TrialAllocation.arm(seed: seed, studyID: "P-\($0)") }
        let development = arms.filter { $0 == .development }.count
        #expect((1_850...2_150).contains(development), "two thirds of 3,000 is 2,000: \(development)")
        #expect(arms == (0..<3_000).map { TrialAllocation.arm(seed: seed, studyID: "P-\($0)") }, "deterministic")
    }

    @Test("SplitMix64 gives the reference stream; Lemire's index stays in range and is uniform enough")
    func randomStream() {
        var random = TrialRandom(seed: 0)
        // https://prng.di.unimi.it/splitmix64.c with x = 0.
        #expect(random.next() == 0xE220_A839_7B1D_CDAF)
        #expect(random.next() == 0x6E78_9E6A_A1B9_65F4)
        var counts = [0, 0, 0]
        var indices = TrialRandom(seed: TrialConstants.bootstrapSeed)
        for _ in 0..<30_000 { counts[indices.index(below: 3)] += 1 }
        #expect(counts.allSatisfy { (9_500...10_500).contains($0) }, "\(counts)")
    }

    @Test("Percentile interval: index ⌈p · B⌉ − 1; the participant bootstrap is deterministic and degenerate on equal values")
    func bootstrap() throws {
        let sorted = (0..<10_000).map(Double.init)
        let interval = try #require(TrialStatistics.interval(sorted: sorted))
        #expect(interval.lower == 249 && interval.upper == 9_749)
        #expect(TrialStatistics.participantBootstrap([[0.1]]).allSatisfy { $0 == nil }, "one participant has no interval")
        let equal = TrialStatistics.participantBootstrap([[-0.25, -0.25, -0.25]])
        #expect(equal == [TrialStatistics.Interval(lower: -0.25, upper: -0.25)])
        let values = [-0.3, -0.1, 0.0, -0.2, -0.25, 0.05]
        let first = TrialStatistics.participantBootstrap([values, values.map { $0 / 2 }])
        #expect(first == TrialStatistics.participantBootstrap([values, values.map { $0 / 2 }]))
        let main = try #require(first[0])
        #expect(main.lower < -0.1 && main.upper > -0.2 && main.lower <= main.upper)
        #expect(TrialStatistics.sampleSD([1, 2, 3, 4]).map { abs($0 - 1.2909944487358056) < 1e-12 } == true)
        #expect(TrialStatistics.sampleSD([1]) == nil)
    }

    @Test("Moving-block bootstrap: 7-day blocks over the span; one value per day gives a sensible interval; days without pairs count")
    func blockBootstrap() throws {
        // Two pairs a day on 20 of 28 days (days 3, 4, 10, 11, … have none); values spread around their mean.
        let days = (0..<28).filter { $0 % 7 != 3 && $0 % 7 != 4 }.flatMap { [$0, $0] }
        let values = days.indices.map { Double(($0 * 37) % 11) / 10 - 0.5 }
        let mean = values.reduce(0, +) / Double(values.count)
        let interval = try #require(TrialStatistics.blockBootstrap(days: days, values: values))
        #expect(interval.lower < mean && interval.upper > mean && interval.upper - interval.lower < 0.5, "\(interval) around \(mean)")
        #expect(TrialStatistics.blockBootstrap(days: [5, 5], values: [-1, -1]) == TrialStatistics.Interval(lower: -1, upper: -1))
        #expect(TrialStatistics.blockBootstrap(days: [], values: []) == nil)
        #expect(TrialStatistics.blockBootstrap(days: days, values: values) == interval, "deterministic")
    }

    @Test("Calendar: local days, Monday cutoffs, clock slots and timestamps under fixed offsets")
    func calendar() {
        let monday = TrialFixture.day0
        #expect(TrialCalendar.weekCutoff(monday, offset: 0) == monday)
        #expect(TrialCalendar.weekCutoff(monday.addingTimeInterval(-1), offset: 0) == monday.addingTimeInterval(-7 * 86_400))
        #expect(TrialCalendar.weekCutoff(TrialFixture.at(day: 6, hour: 23.9), offset: 0) == monday)
        #expect(TrialCalendar.slot(TrialFixture.at(day: 0, hour: 11.99), offset: 0) == .morning)
        #expect(TrialCalendar.slot(TrialFixture.at(day: 0, hour: 12), offset: 0) == .afternoon)
        #expect(TrialCalendar.slot(TrialFixture.at(day: 0, hour: 18), offset: 0) == .evening)
        #expect(TrialCalendar.slot(TrialFixture.at(day: 0, hour: 11), offset: 8 * 3_600) == .evening)
        #expect(TrialCalendar.timestamp(TrialFixture.at(day: 0, hour: 9.5)) == "2026-11-02 09:30 UTC")
        #expect(TrialCalendar.dateText(day: TrialCalendar.day(TrialFixture.at(day: 60, hour: 1), offset: 0)) == "2027-01-01")
        #expect(TrialCalendar.day(TrialFixture.at(day: 0, hour: 20), offset: 5 * 3_600) == TrialCalendar.day(monday, offset: 0) + 1)
    }

    @Test("Text: fixed decimals by integer arithmetic, explicit signs, λ names")
    func text() {
        #expect(TrialText.fixed(0.1235) == "0.124" || TrialText.fixed(0.1235) == "0.123")
        #expect(TrialText.fixed(-0.04) == "-0.040")
        #expect(TrialText.fixed(-0.0001) == "0.000")
        #expect(TrialText.signed(0.012) == "+0.012" && TrialText.signed(-0.5) == "-0.500" && TrialText.signed(0) == "0.000")
        #expect(TrialText.percent(0.1234) == "12.3 %")
        #expect(TrialConstants.candidates.map { TrialText.lambda($0.lambda) } == ["0.25", "0.5", "1", "2", "4"])
    }
}

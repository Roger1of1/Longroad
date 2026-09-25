import Foundation
import Ingestion
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 高原行（阶段 7 Task 2 的 `.altitudeTrips` 场景）。
@Suite("AltitudeTrip：SpO₂ 随海拔与习服、时区与 TRAVEL")
struct AltitudeTripTests {

    /// 种子 20260923 前 40 人里有高原行的用户。
    private static let travelers: [SyntheticUser] = (0..<40).map {
        SyntheticUser.generate(populationSeed: 20_260_923, userIndex: $0, dayRange: 900...900)
    }.filter { !AltitudeTrip.trips(for: $0).isEmpty }

    @Test("高原：SpO₂ 降幅随海拔单调、随夜数按 0.8^k 衰减（注入跑 − 成对空跑逐夜等于模型值）")
    func spo2DropScalesWithAltitudeAndAcclimatizes() throws {
        #expect(Self.travelers.count >= 5)
        var firstNightDrops: [(meters: Double, drop: Double)] = []
        for user in Self.travelers.prefix(6) {
            let effects = EffectSchedule.effects(for: .altitudeTrips, user: user)
            let null = PhysiologyModel.observe(user: user, effects: [])
            let injected = PhysiologyModel.observe(user: user, effects: effects)
            for effect in effects {
                guard case .altitude(let trip) = effect else { continue }
                for night in trip.nights {
                    let k = Double(night - trip.nights.lowerBound)
                    let expected = AltitudeTrip.spo2DropPerKilometer * trip.kilometersAboveThreshold * pow(0.8, k)
                    #expect(abs(trip.spo2Drop(atNight: night) - expected) < 1e-12)
                    if let a = null[night].spo2, let b = injected[night].spo2, a < 100 {
                        #expect(abs((a - b) - expected) < 1e-9, "第 \(night) 夜")
                    }
                    if night > trip.nights.lowerBound {
                        #expect(abs(trip.spo2Drop(atNight: night) / trip.spo2Drop(atNight: night - 1) - 0.8) < 1e-12)
                    }
                }
                #expect(trip.spo2Drop(atNight: trip.nights.upperBound + 1) == 0)
                #expect(trip.meters >= 2_000 && trip.meters < 3_500 && (3...10).contains(trip.nights.count))
                firstNightDrops.append((trip.meters, trip.spo2Drop(atNight: trip.nights.lowerBound)))
            }
        }
        let sorted = firstNightDrops.sorted { $0.meters < $1.meters }
        #expect(sorted.count > 5)
        #expect(zip(sorted, sorted.dropFirst()).allSatisfy { $0.drop < $1.drop })
    }

    @Test("高原段 70% 不改时区（不会被 TRAVEL 吃掉）：不跨时区的段生产序列器不打 TRAVEL，跨时区的段打")
    func mostTripsStayInTheHomeZone() throws {
        let trips = (0..<120).flatMap { index -> [AltitudeTrip] in
            let seed = ReplayConfiguration.tuningSeeds[index % 3]
            return AltitudeTrip.trips(for: SyntheticUser.generate(populationSeed: seed, userIndex: index / 3, dayRange: 900...900))
        }
        #expect(trips.count > 40)
        let sameZone = Double(trips.filter { $0.timezoneShiftHours == 0 }.count) / Double(trips.count)
        #expect(sameZone > 0.55 && sameZone < 0.85, "不跨时区 \(sameZone)")
        #expect(trips.allSatisfy { $0.timezoneShiftHours == 0 || (2...6).contains(abs($0.timezoneShiftHours)) })

        var sameZoneNights = 0
        var crossZoneTravel = 0
        for user in Self.travelers.prefix(8) {
            let effects = EffectSchedule.effects(for: .altitudeTrips, user: user)
            let observations = PhysiologyModel.observe(user: user, effects: effects)
            let records = RecordAssembler.assemble(user: user, observations: observations)
            let rows = UserReplay.rows(records: records, anchor: nil)
            let nights = UserReplay.nights(rows: rows, records: records)
            for effect in effects {
                guard case .altitude(let trip) = effect else { continue }
                for (row, night) in zip(rows, nights) where trip.nights.contains(night) && records.nightByCycle[row.cycleID] != nil {
                    #expect(observations[night].timezoneOffsetSeconds == user.nights[night].offsetSeconds + trip.timezoneShiftHours * 3600)
                    if trip.timezoneShiftHours == 0 {
                        sameZoneNights += 1
                        #expect(!row.labels.contains(.travel))
                    } else if row.labels.contains(.travel) {
                        crossZoneTravel += 1
                    }
                }
            }
        }
        #expect(sameZoneNights > 10)
        #expect(crossZoneTravel > 0)
    }
}

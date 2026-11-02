import Foundation
import Testing
import VitalsCore
@testable import AppCore

/// 点开通知的落点（阶段 6 Task 9，裁定 R-P6-12）：急性与周报的 id 解析出送出时的记录，按语言重新渲染；走动提醒与未知 id 没有落点。
@Suite("通知落点 NotificationLandingResolver")
struct NotificationLandingResolverTests {

    private static let at = Date(timeIntervalSince1970: 1_790_000_000)

    private static let acuteFacts = NotificationFacts(
        layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 3, windowWeeks: nil,
        cause: .label("TRAINING"), action: nil
    )
    private static let weeklyFacts = NotificationFacts(
        layer: .longTerm, featureKey: "sleepRHR", worsening: true, consecutiveNights: nil, windowWeeks: 8, cause: nil, action: nil
    )

    private static func record(id: String, kind: NotificationKind, facts: NotificationFacts, cycleID: String? = nil) -> NotificationRecord {
        NotificationRecord(
            id: id, kind: kind, cycleID: cycleID, dayIndex: cycleID == nil ? nil : 120, deliverAt: at, channel: .push, facts: facts
        )
    }

    private static var records: [NotificationRecord] {
        [
            record(id: "acute.2026-09-20", kind: .acuteInitial, facts: acuteFacts, cycleID: "2026-09-20"),
            record(id: "weekly.2800", kind: .weekly, facts: weeklyFacts),
        ]
    }

    @Test("weekly.<周序号> 与 acute.<周期号> 解析出记录，两种语言的标题正文与 NotificationCopy.render 逐字相同（the record, as pushed）")
    func resolvesAcuteAndWeekly() throws {
        for language in CopyLanguage.allCases {
            let acute = try #require(NotificationLandingResolver.landing(notificationID: "acute.2026-09-20", records: Self.records, language: language))
            let acuteRecord = try #require(Self.records.first { $0.id == "acute.2026-09-20" })
            let acuteCopy = NotificationCopy.render(acuteRecord, language: language)
            #expect(acute == NotificationLanding(
                notificationID: "acute.2026-09-20", kind: .acuteInitial, title: acuteCopy.title, body: acuteCopy.body
            ))

            let weekly = try #require(NotificationLandingResolver.landing(notificationID: "weekly.2800", records: Self.records, language: language))
            let weeklyCopy = NotificationCopy.render(Self.weeklyFacts, language: language)
            #expect(weekly == NotificationLanding(notificationID: "weekly.2800", kind: .weekly, title: weeklyCopy.title, body: weeklyCopy.body))
        }
        // 两种语言确实不同（按点开那一刻的语言渲染，不是存下来的文字）。
        let en = NotificationLandingResolver.landing(notificationID: "weekly.2800", records: Self.records, language: .en)
        let zh = NotificationLandingResolver.landing(notificationID: "weekly.2800", records: Self.records, language: .zhHans)
        #expect(en?.title != zh?.title)
    }

    @Test("R3 改写过的急性通知：落点换成改写后的一版（两种语言；since decision 12 F5 it names no cause），标 isRevised；别的急性通知与周报照原文")
    func revisedAcuteShowsRevision() throws {
        let revision = NotificationRevision(
            notificationID: "acute.2026-09-20", dayIndex: 120, label: "TRANSIENT_IMMUNE", revisedAt: Self.at.addingTimeInterval(86_400)
        )
        for language in CopyLanguage.allCases {
            let landing = try #require(NotificationLandingResolver.landing(
                notificationID: "acute.2026-09-20", records: Self.records, revisions: [revision], language: language
            ))
            let revised = NotificationCopy.renderRevision(label: "TRANSIENT_IMMUNE", language: language)
            #expect(landing == NotificationLanding(
                notificationID: "acute.2026-09-20", kind: .acuteInitial, title: revised.title, body: revised.body, isRevised: true
            ))
            #expect(!landing.body.contains(NotificationCopy.labelName("TRANSIENT_IMMUNE").text(language)), "F5: no inferred cause")
            #expect(landing.title != NotificationCopy.render(Self.acuteFacts, language: language).title)
        }
        #expect(NotificationCopy.renderRevision(label: "TRANSIENT_IMMUNE", language: .zhHans).title == "更新：短暂的变化，已回稳")

        // 改写只认同一个 id：别的急性通知、周报照原文（周报 id 即便混进改写里也不换）。
        let other = NotificationRevision(notificationID: "acute.2026-01-01", dayIndex: 1, label: "TRANSIENT_IMMUNE", revisedAt: Self.at)
        let weeklyRevision = NotificationRevision(notificationID: "weekly.2800", dayIndex: 1, label: "TRANSIENT_IMMUNE", revisedAt: Self.at)
        let acute = NotificationLandingResolver.landing(
            notificationID: "acute.2026-09-20", records: Self.records, revisions: [other], language: .en
        )
        #expect(acute?.isRevised == false)
        let acuteRecord = try #require(Self.records.first)
        #expect(acute?.body == NotificationCopy.render(acuteRecord, language: .en).body)
        let weekly = NotificationLandingResolver.landing(
            notificationID: "weekly.2800", records: Self.records, revisions: [weeklyRevision], language: .en
        )
        #expect(weekly?.isRevised == false)
        #expect(weekly?.body == NotificationCopy.render(Self.weeklyFacts, language: .en).body)
    }

    @Test("A cluster's later red night (decision 12, F3): the push's card shows the latest update, without the first push's health-professional line")
    func updatedAcuteShowsTheLatestNight() throws {
        func update(_ nights: Int, at offset: TimeInterval, id: String = "acute.2026-09-20") -> NotificationUpdate {
            NotificationUpdate(
                notificationID: id, cycleID: "2026-09-2\(nights)", dayIndex: 120 + nights,
                facts: NotificationFacts(
                    layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: nights, windowWeeks: nil,
                    cause: .commonExternal, action: nil, secondaryChannel: "respiratoryRate"
                ),
                updatedAt: Self.at.addingTimeInterval(offset)
            )
        }
        let updates = [update(4, at: 86_400), update(6, at: 3 * 86_400), update(9, at: 4 * 86_400, id: "acute.other")]
        for language in CopyLanguage.allCases {
            let landing = try #require(NotificationLandingResolver.landing(
                notificationID: "acute.2026-09-20", records: Self.records, updates: updates, language: language
            ))
            let latest = NotificationCopy.render(updates[1].facts, language: language)
            #expect(landing == NotificationLanding(
                notificationID: "acute.2026-09-20", kind: .acuteInitial, title: latest.title, body: latest.body
            ))
            #expect(!landing.body.contains(NotificationCopy.Acute.healthProfessional.text(language)))
            // Without updates the card repeats the first push, line included.
            let original = try #require(NotificationLandingResolver.landing(
                notificationID: "acute.2026-09-20", records: Self.records, language: language
            ))
            #expect(original.body.hasSuffix(NotificationCopy.Acute.healthProfessional.text(language)))
        }
        // A revision and updates: whichever came last.
        let revision = NotificationRevision(
            notificationID: "acute.2026-09-20", dayIndex: 120, label: "TRANSIENT_IMMUNE", revisedAt: Self.at.addingTimeInterval(2 * 86_400)
        )
        let afterRevision = NotificationLandingResolver.landing(
            notificationID: "acute.2026-09-20", records: Self.records, revisions: [revision], updates: updates, language: .en
        )
        #expect(afterRevision?.isRevised == false, "the update on day 3 came after the revision on day 2")
        let beforeRevision = NotificationLandingResolver.landing(
            notificationID: "acute.2026-09-20", records: Self.records, revisions: [revision], updates: [updates[0]], language: .en
        )
        #expect(beforeRevision?.isRevised == true)
        // The weekly summary ignores updates.
        let weekly = NotificationLandingResolver.landing(
            notificationID: "weekly.2800", records: Self.records, updates: [update(5, at: 0, id: "weekly.2800")], language: .en
        )
        #expect(weekly?.body == NotificationCopy.render(Self.weeklyFacts, language: .en).body)
    }

    @Test("focus.walk.* 与未知 id → nil；记录里没有的急性 id → nil；同 id 多条取最后一条")
    func walkUnknownAndDuplicates() {
        let walkID = AppCoreConstants.Notification.walkIDPrefix + UUID().uuidString + ".0"
        // 走动 id 即便（不该出现地）混进记录里也不给落点：只认急性与周报两种前缀。
        let withWalk = Self.records + [Self.record(id: walkID, kind: .weekly, facts: Self.weeklyFacts)]
        #expect(NotificationLandingResolver.landing(notificationID: walkID, records: withWalk, language: .en) == nil)
        #expect(NotificationLandingResolver.landing(notificationID: "something.else", records: Self.records, language: .en) == nil)
        #expect(NotificationLandingResolver.landing(notificationID: "", records: Self.records, language: .en) == nil)
        #expect(NotificationLandingResolver.landing(notificationID: "acute.2026-01-01", records: Self.records, language: .en) == nil)
        #expect(NotificationLandingResolver.landing(notificationID: "weekly.2800", records: [], language: .en) == nil)

        // 周报每次重算覆盖同一个 id：取最后一条（按记录时刻升序的最后）。
        let revised = NotificationFacts(
            layer: .behavior, featureKey: "steps", worsening: false, consecutiveNights: nil, windowWeeks: 8, cause: nil, action: nil
        )
        let twice = Self.records + [Self.record(id: "weekly.2800", kind: .weekly, facts: revised)]
        let landing = NotificationLandingResolver.landing(notificationID: "weekly.2800", records: twice, language: .en)
        #expect(landing?.body == NotificationCopy.render(revised, language: .en).body)
        #expect(landing?.body != NotificationCopy.render(Self.weeklyFacts, language: .en).body)
    }
}

import Foundation
import Testing

/// The pricing baseline's three products (Roger, 20 November 2026; CLAUDE.md, "Pricing baseline"): the local StoreKit configuration
/// (`App/StoreKit/Longroad.storekit`, what Xcode runs and the StoreKit tests buy) and `EntitlementProduct` (AppCore) name the same
/// three product IDs letter for letter, with the types and periods App Store Connect must have; and no code that ships writes a
/// price the app charges (prices come from StoreKit's `displayPrice`). Reads files only, so it runs on Linux too.
@Suite("Source: the three StoreKit products and no written prices")
struct StoreKitConfigurationGuardTests {

    static let yearly = "com.longroad.app.yearly"
    static let monthly = "com.longroad.app.monthly"
    static let lifetime = "com.longroad.app.unlock"

    static func configuration() throws -> [String: Any] {
        let url = RepositorySources.root.appendingPathComponent("App/StoreKit/Longroad.storekit")
        let data = try Data(contentsOf: url)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test("Longroad.storekit: the lifetime is the one non-consumable; one group \"Longroad\" holds yearly (P1Y, two free weeks) and monthly (P1M, no offer); no Family Sharing")
    func configurationHasTheThreeTiers() throws {
        let configuration = try Self.configuration()
        let products = try #require(configuration["products"] as? [[String: Any]])
        #expect(products.count == 1)
        let lifetime = try #require(products.first)
        #expect(lifetime["productID"] as? String == Self.lifetime)
        #expect(lifetime["type"] as? String == "NonConsumable")
        #expect(lifetime["familyShareable"] as? Bool == false)

        let groups = try #require(configuration["subscriptionGroups"] as? [[String: Any]])
        #expect(groups.count == 1)
        let group = try #require(groups.first)
        #expect(group["name"] as? String == "Longroad")
        let subscriptions = try #require(group["subscriptions"] as? [[String: Any]])
        #expect(subscriptions.compactMap { $0["productID"] as? String } == [Self.yearly, Self.monthly])
        for subscription in subscriptions {
            #expect(subscription["type"] as? String == "RecurringSubscription")
            #expect(subscription["familyShareable"] as? Bool == false)
            #expect(subscription["subscriptionGroupID"] as? String == group["id"] as? String)
        }
        let yearly = try #require(subscriptions.first)
        #expect(yearly["recurringSubscriptionPeriod"] as? String == "P1Y")
        #expect(yearly["groupNumber"] as? Int == 1, "yearly ranks above monthly: monthly → yearly is an upgrade")
        let offer = try #require(yearly["introductoryOffer"] as? [String: Any], "the yearly plan's free trial")
        #expect(offer["paymentMode"] as? String == "free")
        #expect(offer["subscriptionPeriod"] as? String == "P2W", "two weeks: the 14-day free trial")
        let monthly = try #require(subscriptions.last)
        #expect(monthly["recurringSubscriptionPeriod"] as? String == "P1M")
        #expect(monthly["groupNumber"] as? Int == 2)
        #expect(monthly["introductoryOffer"] == nil, "the monthly plan has no trial")

        let text = try String(contentsOf: RepositorySources.root.appendingPathComponent("App/StoreKit/Longroad.storekit"), encoding: .utf8)
        #expect(!text.contains("trial14"), "the retired $0 trial product is gone")
    }

    @Test("Longroad.storekit carries the baseline's prices: $39.99 a year, $7.99 a month, $99.99 for the lifetime (local test data only)")
    func configurationPricesFollowTheBaseline() throws {
        let configuration = try Self.configuration()
        let products = try #require(configuration["products"] as? [[String: Any]])
        let groups = try #require(configuration["subscriptionGroups"] as? [[String: Any]])
        let subscriptions = try #require(groups.first?["subscriptions"] as? [[String: Any]])
        var prices: [String: String] = [:]
        for product in products + subscriptions {
            if let id = product["productID"] as? String, let price = product["displayPrice"] as? String {
                prices[id] = price
            }
        }
        #expect(prices == [Self.yearly: "39.99", Self.monthly: "7.99", Self.lifetime: "99.99"])
    }

    @Test("EntitlementProduct names the same three IDs, and nothing names the retired trial product")
    func codeNamesTheSameProducts() throws {
        let source = try String(
            contentsOf: RepositorySources.root.appendingPathComponent("Sources/AppCore/Entitlement/EntitlementProduct.swift"), encoding: .utf8
        )
        for line in ["case yearly = \"\(Self.yearly)\"", "case monthly = \"\(Self.monthly)\"", "case lifetime = \"\(Self.lifetime)\""] {
            #expect(source.contains(line), "EntitlementProduct lacks \(line)")
        }
        for (path, text) in try RepositorySources.swiftFiles(in: ["App", "Sources", "Widget", "Shared"]) {
            for line in Self.codeLines(text) {
                #expect(!line.contains("com.longroad.app.trial14"), "\(path) names the retired trial product: \(line)")
            }
        }
    }

    /// Each line of `text` without its `//` comment (a doc comment may name a price or the retired product as history).
    static func codeLines(_ text: String) -> [Substring] {
        text.split(separator: "\n").map { line in line.range(of: "//").map { line[..<$0.lowerBound] } ?? line }
    }

    /// The baseline's amounts as a price would be written.
    static let pricePattern = #"(?<![0-9.])(39\.99|7\.99|99\.99|59\.99|12\.99)(?![0-9])"#

    @Test("No shipping code writes a price: App (outside the DEBUG UI-test store), Widget, Shared and the packages carry none of the baseline's amounts outside comments")
    func noWrittenPrices() throws {
        let folders = ["App", "Widget", "Shared", "Sources/AppCore", "Sources/AppPresentation", "Sources/WidgetCore"]
        let files = try RepositorySources.swiftFiles(in: folders)
        #expect(!files.isEmpty)
        for (path, text) in files where !path.hasPrefix("App/Debug/") {
            for code in Self.codeLines(text) {
                #expect(code.range(of: Self.pricePattern, options: .regularExpression) == nil, "\(path) writes a price: \(code)")
            }
        }
    }
}

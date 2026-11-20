import Foundation

/// The three things Longroad sells on the App Store (pricing baseline, Roger, 20 November 2026; CLAUDE.md, "Pricing baseline";
/// `docs/plans/2026-11-20-pricing-storekit-implementation.md`).
///
/// - `yearly`: an auto-renewable subscription, $39.99 a year, with Apple's introductory offer of two weeks free (the 14-day free
///   trial; StoreKit says who is eligible). The main plan, selected by default on the paywall.
/// - `monthly`: an auto-renewable subscription in the same group, $7.99 a month, no trial. The anchor: the yearly costs about five
///   months of it.
/// - `lifetime`: a non-consumable, $99.99, with $59.99 as an early-bird price for the first three months (a scheduled price change
///   in App Store Connect). It keeps the product ID of the earlier one-time unlock (`com.longroad.app.unlock`, the same type),
///   with a new name and price: nobody bought it before the change, and a non-consumable's ID cannot be reused for another type.
///
/// Prices are never written in code: the app shows StoreKit's `displayPrice` (`EntitlementProductInfo`). The IDs must match App
/// Store Connect and `App/StoreKit/Longroad.storekit` letter for letter (`EntitlementPolicyTests` pins the literals). The
/// earlier $0 non-consumable "14-day Trial" (`com.longroad.app.trial14`) is retired: the trial is now the yearly plan's
/// introductory offer.
public enum EntitlementProduct: String, Sendable, CaseIterable, Codable {
    case yearly = "com.longroad.app.yearly"
    case monthly = "com.longroad.app.monthly"
    case lifetime = "com.longroad.app.unlock"

    /// The two auto-renewable subscriptions (one subscription group, "Longroad").
    public static let subscriptions: [EntitlementProduct] = [.yearly, .monthly]

    /// An auto-renewable subscription (yearly or monthly); false for the lifetime purchase.
    public var isSubscription: Bool {
        self != .lifetime
    }
}

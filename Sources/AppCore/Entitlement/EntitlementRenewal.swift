import Foundation

/// A value mirror of one `Product.SubscriptionInfo.Status` (the subscription group's renewal state and renewal info), as the
/// StoreKit adapter reads it; AppCore does not import StoreKit, and the policy (`EntitlementPolicy`) reads only these fields.
///
/// The policy takes two things from it that the transactions do not say: Apple's **billing grace period** (`inGracePeriod` with
/// `gracePeriodEndsAt`: Apple could not renew, keeps trying, and the app keeps access until then) and whether the plan **will
/// renew** (`willAutoRenew`, for Settings, the widget and the "trial ends within a day" line). As with transactions, an
/// unverified status is mapped too (`isVerified == false`) and ignored by the policy.
public struct EntitlementRenewal: Sendable, Equatable, Codable {
    /// `Product.SubscriptionInfo.RenewalState`.
    public enum State: String, Sendable, Equatable, Codable {
        case subscribed
        case expired
        case inBillingRetryPeriod
        case inGracePeriod
        case revoked
        /// A state this build does not know.
        case unknown
    }

    /// The plan the status is about (`RenewalInfo.currentProductID`).
    public let productID: String
    public let state: State
    /// `RenewalInfo.willAutoRenew`: auto-renew is on.
    public let willAutoRenew: Bool
    /// `RenewalInfo.gracePeriodExpirationDate`: the end of the billing grace period, when there is one.
    public let gracePeriodEndsAt: Date?
    /// The ownership of the status's transaction. A family-shared status gives nothing, as a family-shared transaction.
    public let ownership: EntitlementTransaction.Ownership
    /// Both the status's transaction and its renewal info verified.
    public let isVerified: Bool
    /// `RenewalInfo.signedDate` (the App Store server's clock): one more floor against a clock moved back (R-P5-B2).
    public let signedDate: Date?

    public init(
        productID: String, state: State, willAutoRenew: Bool, gracePeriodEndsAt: Date? = nil,
        ownership: EntitlementTransaction.Ownership = .purchased, isVerified: Bool, signedDate: Date? = nil
    ) {
        self.productID = productID
        self.state = state
        self.willAutoRenew = willAutoRenew
        self.gracePeriodEndsAt = gracePeriodEndsAt
        self.ownership = ownership
        self.isVerified = isVerified
        self.signedDate = signedDate
    }

    /// The known plan; nil for a product ID this build does not sell.
    public var product: EntitlementProduct? {
        EntitlementProduct(rawValue: productID)
    }
}

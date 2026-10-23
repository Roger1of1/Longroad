import Foundation
import Ingestion
import VitalsCore
import WhoopClient

/// Placeholders for the WHOOP slots of the composition root in the public build (`BuildVariant.whoopAvailable == false`; public
/// release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md, section 4). In that build the real WHOOP reader
/// (`WhoopAPIAdapter`), the authorizer (`WebWhoopAuthorizer`), the keychain credential store (`KeychainCredentialStore`), the
/// traffic governor and the revoke transport are never constructed. These stand in for them: nothing here touches the network
/// or the keychain, and every read answers "not connected". The night source is fixed to Apple Watch in that build
/// (`NightSourceResolution`), so the settlement and the backfill read Apple nights and never call these readers.
enum WhoopUnavailable {

    /// Thrown by every WHOOP action the public build is asked to take (none of its screens offers one).
    struct NotInThisBuild: Error {}

    /// The WHOOP reader slot: every read is `WhoopReadError.notConnected`, every backfill page is empty.
    struct Reader: WhoopReading, WhoopBackfillReading {
        func recentCycles() async throws -> [CycleRecord] { throw WhoopReadError.notConnected }
        func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? { throw WhoopReadError.notConnected }
        func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] { throw WhoopReadError.notConnected }
        func cycles(start: Date, end: Date?) async throws -> [CycleRecord] { throw WhoopReadError.notConnected }
        func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] { throw WhoopReadError.notConnected }

        func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord> {
            WhoopPage(records: [], nextToken: nil)
        }

        func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord> {
            WhoopPage(records: [], nextToken: nil)
        }

        func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord> {
            WhoopPage(records: [], nextToken: nil)
        }

        func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord> {
            WhoopPage(records: [], nextToken: nil)
        }
    }

    /// The credential slot: always empty, never stores anything. WHOOP credentials an internal build left in the keychain stay
    /// there untouched (the keychain is not opened).
    struct Credentials: WhoopCredentialStore, WhoopClientCredentialWriting {
        func clientID() throws -> String { throw WhoopError.missingCredentials }
        func clientSecret() throws -> String? { nil }
        func tokens() throws -> WhoopTokens? { nil }
        func save(_ tokens: WhoopTokens) throws { throw NotInThisBuild() }
        func clearTokens() throws {}
        func removeAll() throws {}
        func storeClientCredentials(id: String, secret: String?) throws { throw NotInThisBuild() }
    }

    /// The OAuth slot: refuses without opening a browser.
    struct Authorizer: WhoopAuthorizing {
        @MainActor func authorize(credentials: any WhoopCredentialStore, session: WhoopSession) async throws {
            throw NotInThisBuild()
        }
    }

    /// The revoke slot: sends nothing. Unreachable in practice: with no tokens the revoker has nothing to revoke.
    struct RevokeTransport: APIDeleteTransport {
        func delete(url: URL, bearer: String) async throws -> HTTPURLResponse {
            throw NotInThisBuild()
        }
    }
}

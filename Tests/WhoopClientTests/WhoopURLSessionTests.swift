import Foundation
import Testing
@testable import WhoopClient

/// WHOOP traffic goes through an ephemeral session without a URL cache (29 October 2026): no WHOOP response is written to
/// the app's on-disk HTTP cache, which "Delete All Data" does not reach.
@Suite("WHOOP URL session")
struct WhoopURLSessionTests {

    @Test("The WHOOP session keeps no URL cache and ignores any local cache")
    func sessionHasNoCache() {
        let configuration = WhoopURLSession.shared.configuration
        #expect(configuration.urlCache == nil)
        #expect(configuration.requestCachePolicy == .reloadIgnoringLocalCacheData)
        #expect(WhoopURLSession.shared !== URLSession.shared)
    }
}

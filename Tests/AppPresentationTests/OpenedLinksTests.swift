import AppCore
import Foundation
import SceneEngine
import Testing
@testable import AppPresentation

/// The link the app was opened with, between the root that hears it and the screen that follows it (`OpenedLinks`).
@Suite("The link the app was opened with")
@MainActor
struct OpenedLinksTests {

    private func url(_ string: String) throws -> URL { try #require(URL(string: string)) }

    @Test("A link that comes before any screen stands waits for the first one, and is followed once")
    func waitsAndIsFollowedOnce() throws {
        let links = OpenedLinks()
        #expect(links.take() == nil)
        #expect(links.opened(try url("longroad://scene")) == .scene)
        #expect(links.waiting == .scene)
        #expect(links.take() == .scene)
        #expect(links.waiting == nil && links.take() == nil)
    }

    @Test("Two links are one waiting link, and the same one can come again")
    func theSameAgain() throws {
        let links = OpenedLinks()
        links.opened(try url("longroad://scene"))
        links.opened(try url("longroad://scene"))
        #expect(links.take() == .scene && links.take() == nil)
        links.opened(try url("longroad://scene"))
        #expect(links.take() == .scene)
    }

    @Test("WHOOP's callback and a link nobody knows are told to the root and not kept; a waiting link stays")
    func nothingElseIsKept() throws {
        let links = OpenedLinks()
        links.opened(try url("longroad://scene"))
        #expect(links.opened(try url("longroad://whoop/callback?code=abc&state=xyz")) == .whoopCallback)
        #expect(links.opened(try url("https://example.com/scene")) == .unknown)
        #expect(links.take() == .scene)
    }
}

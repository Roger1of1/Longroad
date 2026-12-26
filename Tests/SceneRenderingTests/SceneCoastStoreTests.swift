import Dispatch
import Foundation
import Synchronization
import Testing
@testable import SceneRendering

/// How the coast's pictures are decoded and kept (26 December 2026): the store alone, with a stand-in for what decodes them, so it runs
/// on Linux too (tools/linux-check/Package.swift.linux). How much room there is: `SceneCoastLayoutTests`.
@Suite("The coast's decoded pictures")
struct SceneCoastStoreTests {

    /// Stands for ImageIO: a picture is its file's name and holds one byte. It says what it was asked to decode, and may do something
    /// while it decodes a file.
    private final class Decoder: Sendable {
        private let asked = Mutex<[String]>([])
        private let during = Mutex<[String: @Sendable () -> Void]>([:])

        func decode(_ file: String) -> String? {
            asked.withLock { $0.append(file) }
            let meanwhile: (@Sendable () -> Void)? = during.withLock { $0.removeValue(forKey: file) }
            meanwhile?()
            return file.hasPrefix("broken") ? nil : file
        }

        func once(decoding file: String, _ action: @escaping @Sendable () -> Void) {
            during.withLock { $0[file] = action }
        }

        /// What was decoded since the last time this was asked.
        func news() -> [String] {
            asked.withLock { asked in
                defer { asked = [] }
                return asked.sorted()
            }
        }
    }

    private static func store(_ decoder: Decoder) -> SceneCoastStore<String> {
        SceneCoastStore(bytes: { _ in 1 }, decode: { decoder.decode($0) })
    }

    @Test("a picture found is given, whatever is let go of while the rest is decoded")
    func oneLook() {
        let decoder = Decoder()
        let store = Self.store(decoder)
        #expect(store.pictures(["sky"], room: 2) != nil)
        // Before the sea is decoded, another picture has taken all the room: the sky is no longer kept.
        decoder.once(decoding: "sea") { _ = store.pictures(["grass", "path"], room: 2) }
        #expect(store.pictures(["sky", "sea"], room: 2) == ["sky": "sky", "sea": "sea"])
        #expect(decoder.news() == ["grass", "path", "sea", "sky"], "the sky once")
    }

    /// What was seen on 26 December 2026: at five in the afternoon Home and the Energy page's skies were drawn by turns, the pictures of
    /// both lights were decoded behind them and did not fit, and in half of the minutes one of them stood on the old painted hill.
    @Test("two pictures of one coast asked for by turns while the light to come is decoded behind them: each is given every time")
    func turns() {
        let decoder = Decoder()
        let store = SceneCoastStore<String>(bytes: { _ in 1 }) { file in
            usleep(20)
            return decoder.decode(file)
        }
        let layers: [String] = ["bay", "dunes", "path", "bank"]
        let home = Set(layers.map { "\($0) clear" })
        let toCome: Set<String> = home.union(layers.map { "\($0) night" })
        for turn in 0..<400 {
            let sky: Set<String> = ["bay \(turn % 2)", "dunes \(turn % 2)"]
            #expect(store.pictures(home, room: 6)?.count == 4, "Home, turn \(turn)")
            store.decodeAhead(toCome, room: 6)
            #expect(store.pictures(sky, room: 6)?.count == 2, "the page's sky, turn \(turn)")
        }
    }

    @Test("what is being decoded ahead is waited for, not decoded a second time; what is there already is not decoded again")
    func ahead() {
        let decoder = Decoder()
        let store = Self.store(decoder)
        decoder.once(decoding: "bay") { usleep(50_000) }
        store.decodeAhead(["bay", "dunes"], room: 4)
        store.decodeAhead(["bay", "dunes", "path"], room: 4)
        #expect(store.pictures(["bay", "path"], room: 4)?.count == 2)
        store.decodeAhead(["bay", "path"], room: 4)
        #expect(store.pictures(["bay", "dunes"], room: 4)?.count == 2)
        #expect(decoder.news() == ["bay", "dunes", "path"])
    }

    @Test("when there is no room for more the one asked for longest ago goes; those just asked for stay whatever they come to")
    func room() {
        let decoder = Decoder()
        let store = Self.store(decoder)
        for file in ["one", "two", "one", "three"] { #expect(store.pictures([file], room: 2) != nil) }
        #expect(decoder.news() == ["one", "three", "two"])
        #expect(store.pictures(["one", "three"], room: 2)?.count == 2)
        #expect(decoder.news().isEmpty, "both are kept")
        #expect(store.pictures(["two"], room: 2) != nil && decoder.news() == ["two"], "it had gone")
        // No room at all, as in the widget's process: what is on screen, and nothing beside it.
        #expect(store.pictures(["one", "two", "three"], room: 0)?.count == 3)
        _ = decoder.news()
        #expect(store.pictures(["one", "two", "three"], room: 0)?.count == 3 && decoder.news().isEmpty)
        #expect(store.pictures(["four"], room: 0) != nil && store.pictures(["one"], room: 0) != nil)
        #expect(decoder.news() == ["four", "one"])
    }

    @Test("in the background and when memory is short only what was asked for last stays")
    func keepOnlyLast() {
        let decoder = Decoder()
        let store = Self.store(decoder)
        #expect(store.pictures(["day", "night"], room: 9)?.count == 2)
        #expect(store.pictures(["day"], room: 9) != nil)
        // The queue has one in hand meanwhile: nobody has seen it yet, so it goes as well.
        let gone = DispatchSemaphore(value: 0)
        decoder.once(decoding: "morning") { _ = gone.wait(timeout: .now() + 5) }
        store.decodeAhead(["morning"], room: 9)
        store.keepOnlyLast()
        gone.signal()
        #expect(store.pictures(["day"], room: 9) != nil)
        // What is decoded ahead after it comes when the queue has done all that.
        store.decodeAhead(["noon"], room: 9)
        #expect(store.pictures(["noon", "day"], room: 9)?.count == 2)
        #expect(decoder.news() == ["day", "morning", "night", "noon"], "the day once: it stayed")
        #expect(store.pictures(["night", "morning"], room: 9)?.count == 2)
        #expect(decoder.news() == ["morning", "night"], "both had gone")
    }

    @Test("without one of its files there is no picture; the others stay for the next time")
    func broken() {
        let decoder = Decoder()
        let store = Self.store(decoder)
        #expect(store.pictures(["bay", "broken dunes"], room: 9) == nil)
        #expect(decoder.news() == ["bay", "broken dunes"])
        store.decodeAhead(["broken dunes"], room: 9)
        #expect(store.pictures(["bay"], room: 9) != nil && store.pictures(["bay", "broken dunes"], room: 9) == nil)
        #expect(!decoder.news().contains("bay"))
    }
}

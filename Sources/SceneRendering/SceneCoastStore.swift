import Dispatch
import Synchronization

/// The coast's pictures as they are decoded and kept (`SceneCoast`), by their files: decoded where they are asked for, side by side, or
/// ahead of time on a queue of their own. When there is no room for more, those asked for longest ago go. All it knows of a picture is how
/// it is decoded and how many bytes it holds, so its tests run on Linux, which has no ImageIO.
///
/// What is asked for is what is given: what one look finds kept, and what is decoded then. Until 26 December 2026 there was a second look
/// at the end, and what the queue had let go meanwhile was missing from it: the old painted hill came back for up to a minute.
final class SceneCoastStore<Picture: Sendable>: Sendable {
    private struct State {
        var kept: [String: Picture] = [:]
        /// The kept files, the one asked for longest ago first.
        var order: [String] = []
        /// What was asked for last (`pictures`).
        var last: Set<String> = []
        /// What the queue has in hand (`decodeAhead`).
        var coming: Set<String> = []
    }

    private let state = Mutex(State())
    private let queue = DispatchQueue(label: "scene-coast.decode", qos: .userInitiated)
    private let bytes: @Sendable (Picture) -> Int
    private let decode: @Sendable (String) -> Picture?

    init(bytes: @escaping @Sendable (Picture) -> Int, decode: @escaping @Sendable (String) -> Picture?) {
        self.bytes = bytes
        self.decode = decode
    }

    /// The pictures of `files`, those not kept decoded now; nil when one cannot be. `room`: how many bytes may stay kept, but these stay
    /// whatever they come to.
    func pictures(_ files: Set<String>, room: Int) -> [String: Picture]? {
        let isComing: Bool = state.withLock { state in
            state.last = files
            return files.contains { state.kept[$0] == nil && state.coming.contains($0) }
        }
        // The queue has one of them in hand. It is waited for, at this thread's priority, instead of decoding the same twice.
        if isComing { queue.sync {} }
        return decoded(files, room: room)
    }

    /// Decodes `files` off this thread where they are not kept, so that they are there when they are asked for.
    func decodeAhead(_ files: Set<String>, room: Int) {
        let isNeeded: Bool = state.withLock { state in
            let missing: Set<String> = files.filter { state.kept[$0] == nil && !state.coming.contains($0) }
            state.coming.formUnion(missing)
            return !missing.isEmpty
        }
        guard isNeeded else { return }
        queue.async { [self] in
            _ = decoded(files, room: room)
            state.withLock { $0.coming.subtract(files) }
        }
    }

    /// Lets go of every picture but those asked for last; of what the queue has in hand, once that is done.
    func keepOnlyLast() {
        letGo()
        queue.async { [self] in letGo() }
    }

    private func letGo() {
        state.withLock { state in
            let last: Set<String> = state.last
            state.kept = state.kept.filter { last.contains($0.key) }
            state.order.removeAll { !last.contains($0) }
        }
    }

    private func decoded(_ files: Set<String>, room: Int) -> [String: Picture]? {
        var found: [String: Picture] = state.withLock { state in state.kept.filter { files.contains($0.key) } }
        let missing: [String] = files.filter { found[$0] == nil }
        if !missing.isEmpty {
            let fresh = Mutex<[String: Picture]>([:])
            DispatchQueue.concurrentPerform(iterations: missing.count) { index in
                let file: String = missing[index]
                guard let picture: Picture = decode(file) else { return }
                fresh.withLock { $0[file] = picture }
            }
            found.merge(fresh.withLock { $0 }) { kept, _ in kept }
        }
        keep(found, room: room)
        return found.count == files.count ? found : nil
    }

    private func keep(_ pictures: [String: Picture], room: Int) {
        state.withLock { state in
            state.kept.merge(pictures) { kept, _ in kept }
            state.order.removeAll { pictures[$0] != nil }
            state.order.append(contentsOf: pictures.keys)
            var held: Int = state.kept.values.reduce(0) { $0 + bytes($1) }
            while held > room, let oldest = state.order.first, pictures[oldest] == nil {
                state.order.removeFirst()
                if let gone = state.kept.removeValue(forKey: oldest) { held -= bytes(gone) }
            }
        }
    }
}

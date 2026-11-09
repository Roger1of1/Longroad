/// A stored property kept on the heap with copy-on-write value semantics: the owning struct holds one reference instead of the
/// value itself, a copy of the struct shares the box, and the first mutation through a shared box copies the value first.
///
/// Why (8 November 2026): `FigureActionPlayer` was about 4.4 KB inline and `FigureActionStage` (a player plus a director with its
/// own player) about 9.4 KB. Unoptimized builds copy such values into many stack frames, and the worker threads of Swift
/// concurrency have 512 KB stacks on Apple platforms (8 MB on Linux): the Mac rounds' `swift test` died with SIGBUS in
/// `ActionPlayerTests.deterministic`, and the same test dies with SIGSEGV on Linux under `ulimit -s 512`. Boxing the largest
/// members (`Loco`, the two `PlayerFrame`s, `Automatic`) keeps the player's own size small; behaviour and every value are
/// unchanged, because a box is never mutated while shared. `FigureActionStage` boxes its director the same way.
///
/// Reading borrows the value in place (`_read`): reading one field of a boxed value (`loco.mode`, `current.joints`) does not copy
/// the whole value out first, which an unoptimized build would otherwise do into a stack temporary at every read.
@propertyWrapper
struct CopyOnWriteBox<Value: Sendable>: Sendable {
    /// Mutated only through `wrappedValue`'s `_modify`, after `isKnownUniquelyReferenced` made it this value's own.
    private final class Storage: @unchecked Sendable {
        var value: Value
        init(_ value: Value) { self.value = value }
    }

    private var storage: Storage

    init(wrappedValue: Value) {
        storage = Storage(wrappedValue)
    }

    var wrappedValue: Value {
        _read { yield storage.value }
        set {
            if isKnownUniquelyReferenced(&storage) {
                storage.value = newValue
            } else {
                storage = Storage(newValue)
            }
        }
        _modify {
            if !isKnownUniquelyReferenced(&storage) { storage = Storage(storage.value) }
            yield &storage.value
        }
    }
}

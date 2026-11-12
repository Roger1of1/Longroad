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
/// Reading in place (12 November 2026). A property that forwards to a box it keeps through addressors (`address` and
/// `uniqueAddress`, as the action player's and the walking rig's do) reads one field of the boxed value (`loco.mode`,
/// `current.joints`) without copying the rest. Used as a property wrapper, the property's own accessors copy the whole value
/// into a stack temporary at every read in an unoptimized build (a `_read` that yields it does too): twelve copies of the
/// 2,122-byte `Loco` in one frame of `FigureActionPlayer.locomotionPose()`, part of the stack a focus-end stretch overflowed on
/// the Mac. The wrapper stays for small or rarely read values (`FigureActionStage.director`, `WalkState.gait`).
@propertyWrapper
struct CopyOnWriteBox<Value: Sendable>: Sendable {
    /// Mutated only through `wrappedValue`'s `set` and `_modify` and through `uniqueAddress`, after `isKnownUniquelyReferenced`
    /// made it this value's own.
    private final class Storage: @unchecked Sendable {
        /// The value, in memory of its own, so that a read can address it in place for as long as the box is borrowed.
        let pointer: UnsafeMutablePointer<Value>

        init(_ value: Value) {
            pointer = UnsafeMutablePointer<Value>.allocate(capacity: 1)
            pointer.initialize(to: value)
        }

        deinit {
            pointer.deinitialize(count: 1)
            pointer.deallocate()
        }
    }

    private var storage: Storage

    init(wrappedValue: Value) {
        storage = Storage(wrappedValue)
    }

    /// A box of `value`, made in the frames of this call (an unoptimized build gives the caller's frame no temporary of it).
    init(making value: @autoclosure () -> Value) {
        storage = Storage(value())
    }

    /// Where the value is, valid while this box is borrowed: for a property that forwards to a box it keeps (the action
    /// player's, whose reads then load only the fields they read: a property wrapper's own accessors copy the whole value).
    var address: UnsafePointer<Value> { UnsafePointer(storage.pointer) }

    /// Where the value is for a change, valid while this box is accessed for it: the value made this box's own first (copied
    /// when the box is shared), as `wrappedValue`'s `_modify` does.
    var uniqueAddress: UnsafeMutablePointer<Value> {
        mutating get {
            if !isKnownUniquelyReferenced(&storage) { storage = Storage(storage.pointer.pointee) }
            return storage.pointer
        }
    }

    var wrappedValue: Value {
        unsafeAddress { address }
        set {
            if isKnownUniquelyReferenced(&storage) {
                storage.pointer.pointee = newValue
            } else {
                storage = Storage(newValue)
            }
        }
        _modify {
            if !isKnownUniquelyReferenced(&storage) { storage = Storage(storage.pointer.pointee) }
            yield &storage.pointer.pointee
        }
    }
}

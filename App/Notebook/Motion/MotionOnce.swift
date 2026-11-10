import AppPresentation
import SwiftUI

// A motion that happens once (docs/specs/notebook-motion.md): ink is written once and then stays, a number settles the first
// time it is read, a card arrives once. The three share one small state machine, `MotionOnceHost`, which asks the app's motion
// memory before it draws anything and starts when its view is in view.

/// Where a once-only motion stands.
enum MotionOncePhase: Sendable, Equatable {
    /// Complete and at rest: already done, or nothing to do.
    case rest
    /// At its start, waiting to run: not yet in view, or held back.
    case armed
    /// Running, or run: on its way to complete.
    case running
}

/// What arms a once-only motion, given what the memory holds at its place.
enum MotionOnceRule: Sendable, Equatable {
    /// The first time, and again whenever the place shows other content: ink re-writes only when its data changes.
    case newContent
    /// Only the first time the place shows anything: a number settles once, the opening plays once.
    case firstOnly
    /// Only when the place showed something else before: words that replace others.
    case changeOnly

    func arms(_ entry: MotionLedger.Entry) -> Bool {
        switch self {
        case .newContent: entry.writes
        case .firstOnly: entry == .first
        case .changeOnly: entry.replaces
        }
    }
}

/// Runs `effect` through a once-only motion's phases for the view it modifies.
///
/// - **Before the first frame** the host looks in the memory (`NotebookMotionMemory`): if the motion is due, the view is drawn
///   at its start from the beginning (`armed`), so nothing is ever shown complete and then taken back; if not, it is complete
///   and stays so (`rest`).
/// - **It runs** when the view is far enough in view (`MotionViewport`, read like the picture's own clock reads it) and
///   released; then the memory records it. A view below the fold waits at its start, unseen, until it is scrolled to.
/// - **Its lead**: paper that is still arriving (`notebookArrival`, or `notBefore`) delays the start by what is left of that.
/// - **It cannot stay at its start**: if the view's geometry is never reported (0.6 s), it runs as if in view.
/// - Only in full motion. The callers do not install the host otherwise (`NotebookMotionMode`), and a host that finds itself
///   in another mode rests.
///
/// The memory is asked while the view is made and written when the motion runs, so a sheet closed before its chart was
/// scrolled to still writes that chart the next time. Content that changes is given a new identity by the caller
/// (`.id(fingerprint)`), so the host starts over for it.
struct MotionOnceHost<Effect: ViewModifier>: ViewModifier {
    let place: String
    let fingerprint: Int
    let rule: MotionOnceRule
    /// False holds the motion at its start (the opening before it begins).
    var isReleased: Bool = true
    /// A moment the motion does not start before (an opening part's turn); nil: when the paper it lies on has arrived.
    var notBefore: Date? = nil
    let effect: (MotionOncePhase, TimeInterval) -> Effect

    @Environment(\.notebookMotion) private var motion
    @Environment(\.notebookMotionMemory) private var memory
    @Environment(\.notebookArrival) private var arrival
    @Environment(\.notebookMotionPlace) private var placePrefix
    /// The phase once the host has decided (`decided`); before that the body reads the memory itself.
    @State private var phase: MotionOncePhase = .rest
    @State private var decided = false
    @State private var inView = false
    /// How long the motion waits after it is told to run.
    @State private var lead: TimeInterval = 0

    /// How long the host waits for its view's geometry before it runs anyway.
    private static var geometryPatience: Duration { .milliseconds(600) }

    func body(content: Content) -> some View {
        content
            .modifier(effect(shownPhase, lead))
            .onGeometryChange(for: Bool.self) { proxy in
                MotionViewport.isInView(frame: CGRect(origin: .zero, size: proxy.size), viewport: proxy.bounds(of: .scrollView))
            } action: { seen in
                report(inView: seen)
            }
            .onChange(of: isReleased) { _, _ in
                runIfReady(inView: inView)
            }
            .task {
                try? await Task.sleep(for: Self.geometryPatience)
                if !decided { report(inView: true) }
            }
    }

    private var key: String { placePrefix + place }

    /// Whether the motion is due, by the memory as it stands.
    private var isDue: Bool {
        motion == .full && rule.arms(memory.entry(key, fingerprint))
    }

    /// The phase drawn now: the decided one, or what the memory says while the view is being made.
    private var shownPhase: MotionOncePhase {
        if decided { return phase }
        return isDue ? .armed : .rest
    }

    /// The view's geometry is known: decide (once), then run when in view.
    private func report(inView seen: Bool) {
        inView = seen
        var current: MotionOncePhase = phase
        if !decided {
            current = isDue ? .armed : .rest
            decided = true
            phase = current
            // A place that shows this without motion has shown it all the same.
            if current == .rest { memory.record(key, fingerprint) }
        }
        if current == .armed { run(inView: seen) }
    }

    private func runIfReady(inView seen: Bool) {
        guard decided, phase == .armed else { return }
        run(inView: seen)
    }

    private func run(inView seen: Bool) {
        guard seen, isReleased else { return }
        // Another view may have written this place in the meantime: then it is there, complete.
        guard isDue else {
            phase = .rest
            return
        }
        memory.record(key, fingerprint)
        let deadline: Date? = notBefore ?? arrival?.settlesAt
        lead = deadline.map { max($0.timeIntervalSinceNow, 0) } ?? 0
        phase = .running
    }
}

/// Sets one environment value for the view it modifies (a once-only motion's state, read by the parts that move).
struct MotionEnvironment<Value>: ViewModifier {
    let keyPath: WritableKeyPath<EnvironmentValues, Value>
    let value: Value

    func body(content: Content) -> some View {
        content.environment(keyPath, value)
    }
}

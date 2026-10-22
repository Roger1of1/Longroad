import WidgetKit

struct RunnerProvider: TimelineProvider {
    func placeholder(in context: Context) -> RunnerEntry {
        RunnerEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (RunnerEntry) -> Void) {
        completion(RunnerEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RunnerEntry>) -> Void) {
        // The system advances the timer text. No per-frame timeline or background loop.
        completion(Timeline(entries: [RunnerEntry(date: .now)], policy: .never))
    }
}

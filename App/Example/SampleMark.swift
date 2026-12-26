import SwiftUI

/// Whose data a sheet shows, where it is not the person's own: its header's stamp says so instead of the page's own stamp (a recorded
/// time, "Since …") or the date (`DetailSheetFrame`, `NotebookHubSheet`), on every page. Set on the sheets of the two screens that draw
/// Home on sample data (`marksSample`); nil everywhere else.
enum SampleMark: Sendable {
    /// "See an example" of the classic Home (`ExampleHomeScreen`).
    case example
    /// The scene Home's sample day (`SampleHomeScreen`), whose page wears the same stamp.
    case sampleDay

    var key: LocalizedStringKey {
        switch self {
        case .example: "scene.example.marker"
        case .sampleDay: "scene.sample.stamp"
        }
    }

    /// Before the names under which the motion memory keeps what was written once (`notebookMotionPlace`).
    fileprivate var place: String {
        switch self {
        case .example: "example."
        case .sampleDay: "sample."
        }
    }
}

extension View {
    /// Marks a sheet over sample data: its stamps say whose data it is, and what is written on it for the first time is still new on the
    /// person's own page of the same name. Nil: the person's own again, on a sheet over one of those (Settings over the sample's Details).
    func marksSample(_ mark: SampleMark?) -> some View {
        environment(\.sampleMark, mark)
            .environment(\.notebookMotionPlace, mark?.place ?? "")
    }
}

private struct SampleMarkKey: EnvironmentKey {
    static let defaultValue: SampleMark? = nil
}

extension EnvironmentValues {
    var sampleMark: SampleMark? {
        get { self[SampleMarkKey.self] }
        set { self[SampleMarkKey.self] = newValue }
    }
}

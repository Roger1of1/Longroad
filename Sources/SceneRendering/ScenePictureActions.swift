import SwiftUI

/// What VoiceOver, Voice Control and Switch Control can do with the picture, by name: the actions of its one element (`SceneView`). On the
/// scene Home, where a touch on the road, the sky's piece or the person opens a page, one for each page (D-UI-29, 25 December 2026;
/// `HomeScenePage`). The hosts hand it in through the environment, because the picture is one element that ignores what lies in it, and
/// an action beside that element would not reach it.
public struct ScenePictureActions: Equatable {
    let names: [String]
    let perform: @MainActor (Int) -> Void

    /// `names`: in the app's language, in the order they are offered; `perform` is handed the place in it.
    public init(names: [String], perform: @escaping @MainActor (Int) -> Void) {
        self.names = names
        self.perform = perform
    }

    /// Two with the same names do the same: a page that is laid out again does not have its picture drawn again for them.
    public static func == (first: ScenePictureActions, second: ScenePictureActions) -> Bool {
        first.names == second.names
    }
}

extension EnvironmentValues {
    /// The picture's actions; nil, the default, where it is a picture and nothing else (the widgets, the classic Home, the pages). A host
    /// that has any hands them in from its first frame on, empty until they are known: coming and going would make the picture another
    /// view and start its figure afresh.
    public var scenePictureActions: ScenePictureActions? {
        get { self[ScenePictureActionsKey.self] }
        set { self[ScenePictureActionsKey.self] = newValue }
    }
}

private struct ScenePictureActionsKey: EnvironmentKey {
    static var defaultValue: ScenePictureActions? { nil }
}

extension View {
    /// Gives the picture's element its actions (`EnvironmentValues.scenePictureActions`).
    @ViewBuilder
    func pictureActions(_ actions: ScenePictureActions?) -> some View {
        if let actions {
            accessibilityActions {
                ForEach(actions.names.indices, id: \.self) { index in
                    Button {
                        actions.perform(index)
                    } label: {
                        Text(verbatim: actions.names[index])
                    }
                }
            }
        } else {
            self
        }
    }
}

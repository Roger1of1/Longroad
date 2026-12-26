import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// Home's picture close up, at the top of a page (docs/plans/2026-12-25-coast-and-pages.md, 4.1; `SceneLayoutMetrics.CloseUp`): on Recovery and
/// Steps the road with him on it, on You today him, from the knees up. The same scene as Home's at the same moment, with the same figure, so
/// that the page opens on what was touched: the scene Home's where that is Home (`SceneHomePicture.parameters`), the coast and the drawn figure
/// (D-UI-27), else the classic Home's, the painted hill and the illustrator's figure. He moves here too; Home under the sheet holds still
/// (`HomePictureCover`).
///
/// The page's words say what the picture shows, so VoiceOver passes over it.
struct PagePicture: View {
    /// What the page is about.
    enum Subject {
        case road
        case person

        /// Where the coast's lighthouse stands, a share of the picture's width: clear of him and of the page's name above it. He stands
        /// where the day has brought him on the road, and in the middle of his own page.
        var tower: Double {
            switch self {
            case .road: 0.64
            case .person: 0.87
            }
        }
    }

    let subject: Subject
    let scene: SceneScreenModel
    let top: PageTop

    /// How high the picture stands at the top of the sheet; it is as wide as the sheet.
    static let height: CGFloat = 196

    var body: some View {
        let parameters: SceneParameters = top.parameters
        let figure: SceneFigureBody? = SceneHomePicture.figureBody(
            model: scene, parameters: parameters, at: top.date, isSample: top.isSample
        )
        let composition: SceneComposition = switch subject {
        case .road: .closeRoad
        case .person: .closeUp(posture: parameters.posture, bodyAge: figure?.body.age)
        }
        let context: SceneRenderContext = .closeUp(
            composition, sketchesOnPage: !parameters.paintsWash, daylight: top.daylight
        )
        SceneView(parameters: parameters, context: context)
            .frame(height: Self.height)
            .environment(\.sceneFigureBody, figure)
            .environment(\.sceneFigureFrames, top.frames)
            .environment(\.sceneCoast, top.coast)
            .environment(\.sceneCoastTower, subject.tower)
            .modifier(HomeFigure.Wiring())
            // The page under the sheet holds its own picture still, and a sheet inherits what its page is told.
            .environment(\.sceneAnimationPaused, false)
            .accessibilityHidden(true)
    }
}

/// The moment a page's picture stands at: what Home draws then, from which drawings, and the light it is lit by. The one place on the pages
/// that asks which Home there is.
struct PageTop {
    let date: Date
    /// A sample day's: its figure is not a beta build's preview.
    let isSample: Bool
    let parameters: SceneParameters
    /// The scene Home's drawn figure and the coast he walks along; both nil on the classic Home, and so in the public build.
    let frames: SceneFigureFrames?
    let coast: SceneCoast?

    @MainActor
    init(scene: SceneScreenModel, date: Date, isSample: Bool) {
        self.date = date
        self.isSample = isSample
        let chrome: SceneChromeState = scene.chrome
        let isSceneHome: Bool = SceneHome.isChosen
        // Nothing on a page explains the mark of where the day is heading, but the Steps page's bar, which draws it itself.
        parameters = isSceneHome
            ? SceneHomePicture.parameters(model: scene, at: date, under: chrome)
            : scene.parameters(at: date, under: chrome).withoutProjectedPosition
        frames = isSceneHome ? DrawnHome.frames : nil
        coast = isSceneHome ? HomeCoast.coast : nil
    }

    var daylight: SceneDaylight { SceneDaylight(at: date, calendar: .autoupdatingCurrent) }

    /// What the words on the picture take their ink from (`PageFrame.daylight`); nil on a sketch.
    var light: SceneDaylight? { parameters.paintsWash ? daylight : nil }

    /// What the words on a page's picture lie on, for their ink (`SceneInk`): the coast where the scene Home has it under the drawn figure,
    /// else the painted sky and hill.
    @MainActor static var lies: SceneInkTable.Picture {
        SceneHome.isChosen && DrawnHome.frames != nil && HomeCoast.coast != nil ? .coastCloseUp : .painted
    }
}

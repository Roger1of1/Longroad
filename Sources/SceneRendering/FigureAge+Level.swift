import FigureRig
import VitalsCore

/// The day's level (`VitalsCore.FigureAgeLevel`, from `SceneParameters.figureAge`) to FigureRig's age of the same name, case by
/// case: the one mapping the body's resolver (`SceneFigureBody.resolved(family:level:)`) and the pose source's pack cell and child
/// day (`RigPoseSource.cell(_:body:)`, `isChildDay(_:)`) read, so a level renamed in one package cannot fall silently to the
/// young figure in the other (20 November 2026, the outside review's F-26: the pose source compared the names' strings). Its own
/// file since then, so tools/figure-rig/app-probe builds it with the pose source.
extension FigureAge {

    /// The catalog's age for a day's level.
    public init(level: FigureAgeLevel) {
        switch level {
        case .child: self = .child
        case .middle: self = .middle
        case .old: self = .old
        }
    }
}

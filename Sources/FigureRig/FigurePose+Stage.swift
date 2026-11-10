import Foundation

extension FigurePose {
    /// The same pose moved by (`x`, `y`) in figure space (PSD px, y down): every strip's map followed by the move.
    public func moved(x: Double, y: Double) -> FigurePose {
        guard x != 0 || y != 0 else { return self }
        var out = self
        for k in out.parts.indices {
            for s in out.parts[k].strips.indices {
                out.parts[k].strips[s].transform.tx += x
                out.parts[k].strips[s].transform.ty += y
            }
        }
        return out
    }
}

extension PartPose {
    /// The key of the attachment's art (`<part>@<attachment>`, the parts lab's `art/attachments/<part>@<name>.png` and the app's
    /// `figure-part-<part>@<attachment>.png`), or nil when the part draws its own image or is hidden.
    public var attachmentKey: String? {
        guard image == nil, let attachment, attachment != Self.hidden, !attachment.isEmpty else { return nil }
        return Self.attachmentKey(part, attachment)
    }

    /// The key of `part`'s attachment `attachment`: `<part>@<attachment>`.
    public static func attachmentKey(_ part: FigurePart, _ attachment: String) -> String {
        part.rawValue + "@" + attachment
    }
}

/// The ground the figure stands on, in figure space (PSD px, x the way the figure faces, y down): the line through the
/// origin at the slope the pose was made for.
public enum FigureGround {
    /// The point of the ground `distance` PSD px along the level from the origin: up the hill (y less) for a rising slope.
    /// Where a figure's root has moved by `distance` (an action player's `distance`), a scene keeps its planted feet in place
    /// by moving the pose there.
    public static func point(along distance: Double, slopeDegrees: Double) -> (x: Double, y: Double) {
        guard distance.isFinite, slopeDegrees.isFinite else { return (0, 0) }
        return (distance, -distance * tan(slopeDegrees * .pi / 180))
    }
}

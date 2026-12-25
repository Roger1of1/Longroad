import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The ground as one straight line across the whole picture (25 December 2026; the plan's section 3.11): he stands where he stood
/// before it. Foundation only: this file also runs on Linux (`tools/linux-check/Package.swift.linux`).
@Suite("One straight hill")
struct SceneStraightHillTests {

    /// The pictures with a ground the app draws: the widget families at their reference size and at a smaller one, Home's frame and
    /// the onboarding example's, and the scene Home on four screens.
    enum Picture: String, CaseIterable, Sendable {
        case small170, small148, medium364, medium321, rectangular172, rectangular160, home, example, screen402, screen375, screen390
        case screen440

        var canvas: SceneCanvas {
            switch self {
            case .small170, .small148: .systemSmall
            case .medium364, .medium321, .example: .systemMedium
            case .rectangular172, .rectangular160: .accessoryRectangular
            case .home, .screen402, .screen375, .screen390, .screen440: .appScreen
            }
        }

        var size: CGSize {
            switch self {
            case .small170: CGSize(width: 170, height: 170)
            case .small148: CGSize(width: 148, height: 148)
            case .medium364: CGSize(width: 364, height: 170)
            case .medium321: CGSize(width: 321, height: 148)
            case .rectangular172: CGSize(width: 172, height: 76)
            case .rectangular160: CGSize(width: 160, height: 72)
            case .home: CGSize(width: 386, height: 428)
            case .example: CGSize(width: 386, height: 204)
            case .screen402: CGSize(width: 402, height: 874)
            case .screen375: CGSize(width: 375, height: 667)
            case .screen390: CGSize(width: 390, height: 844)
            case .screen440: CGSize(width: 440, height: 956)
            }
        }

        /// The app's two wash frames lay the scene out 22 pt from the top and 16 pt from the other sides (`WashMasks`).
        var insets: SceneLayoutInsets {
            guard self == .home || self == .example else { return .zero }
            let height = Double(size.height), width = Double(size.width)
            return SceneLayoutInsets(top: 22 / height, leading: 16 / width, bottom: 16 / height, trailing: 16 / width)
        }

        var isFullScreen: Bool { rawValue.hasPrefix("screen") }

        func layout(_ slope: SlopeTier) -> PlaceholderLayout {
            PlaceholderLayout(
                size: size, canvas: canvas, slope: slope, insets: insets, composition: isFullScreen ? .fullScreen : .framed,
                screenBottomInset: isFullScreen ? FullScreenLayoutTests.bottomInset(size) : 0
            )
        }

        /// How tall the child stood before the change (pt).
        var heightBefore: Double {
            switch self {
            case .small170, .medium364: 61.2
            case .small148, .medium321: 53.28
            case .rectangular172: 45.6
            case .rectangular160: 43.2
            case .home: 146.556
            case .example: 59.76
            case .screen402: 196
            case .screen375: 149.5789
            case .screen390: 189.2723
            case .screen440: 214.389
            }
        }
    }

    /// Where the road ran and where he stood on it at u = 0 and u = 1 (pt) while the line lay level beside the road, as commit
    /// 42d8f9a7 drew it. Without `feet`, he walked the whole road.
    struct Stand: Sendable {
        let picture: Picture
        let slope: SlopeTier
        let start: CGPoint
        let end: CGPoint
        let first: CGPoint
        let last: CGPoint

        init(
            _ picture: Picture, _ slope: SlopeTier, road start: (Double, Double), _ end: (Double, Double),
            feet first: (Double, Double)? = nil, _ last: (Double, Double)? = nil
        ) {
            self.picture = picture
            self.slope = slope
            self.start = CGPoint(x: start.0, y: start.1)
            self.end = CGPoint(x: end.0, y: end.1)
            self.first = first.map { CGPoint(x: $0.0, y: $0.1) } ?? self.start
            self.last = last.map { CGPoint(x: $0.0, y: $0.1) } ?? self.end
        }
    }

    static let before: [Stand] = [
        Stand(.small170, .go, road: (25.5, 132.6154), (122.4, 142.8)),
        Stand(.small170, .steady, road: (25.5, 142.8), (122.4, 142.8)),
        Stand(.small170, .care, road: (25.5, 142.8), (122.4, 123.9645)),
        Stand(.small170, .recover, road: (25.5, 142.8), (122.4, 111.3153)),
        Stand(.small148, .go, road: (22.2, 115.4534), (106.56, 124.32)),
        Stand(.small148, .steady, road: (22.2, 124.32), (106.56, 124.32)),
        Stand(.small148, .care, road: (22.2, 124.32), (106.56, 107.9221)),
        Stand(.small148, .recover, road: (22.2, 124.32), (106.56, 96.9098)),
        Stand(.medium364, .go, road: (29.12, 115.2543), (291.2, 142.8)),
        Stand(.medium364, .steady, road: (29.12, 142.8), (291.2, 142.8)),
        Stand(.medium364, .care, road: (29.12, 142.8), (191.441, 111.248)),
        Stand(.medium364, .recover, road: (29.12, 142.8), (126.2271, 111.248)),
        Stand(.medium321, .go, road: (25.68, 100.0283), (256.8, 124.32)),
        Stand(.medium321, .steady, road: (25.68, 124.32), (256.8, 124.32)),
        Stand(.medium321, .care, road: (25.68, 124.32), (166.9947, 96.8512)),
        Stand(.medium321, .recover, road: (25.68, 124.32), (110.2203, 96.8512)),
        Stand(.rectangular172, .go, road: (19, 61.864), (81.1859, 68.4)),
        Stand(.rectangular172, .steady, road: (19, 68.4), (127.28, 68.4)),
        Stand(.rectangular172, .care, road: (19, 68.4), (52.6248, 61.864)),
        Stand(.rectangular172, .recover, road: (19, 68.4), (39.1157, 61.864)),
        Stand(.rectangular160, .go, road: (18, 58.608), (76.9129, 64.8)),
        Stand(.rectangular160, .steady, road: (18, 64.8), (118.4, 64.8)),
        Stand(.rectangular160, .care, road: (18, 64.8), (49.8551, 58.608)),
        Stand(.rectangular160, .recover, road: (18, 64.8), (37.057, 58.608)),
        Stand(.home, .go, road: (110.518, 324.4616), (275.482, 341.8)),
        Stand(.home, .steady, road: (110.518, 341.8), (275.482, 341.8)),
        Stand(.home, .care, road: (110.518, 341.8), (275.482, 309.7342)),
        Stand(.home, .recover, road: (110.518, 341.8), (275.482, 288.1999)),
        Stand(.example, .go, road: (44.32, 134.651), (299.2, 161.44)),
        Stand(.example, .steady, road: (44.32, 161.44), (299.2, 161.44)),
        Stand(.example, .care, road: (44.32, 161.44), (202.8217, 130.6304)),
        Stand(.example, .recover, road: (44.32, 161.44), (139.1422, 130.6304)),
        Stand(.screen402, .go, road: (86, 631.326), (316, 655.5), feet: (108.12, 633.6509), (264.48, 650.085)),
        Stand(.screen402, .steady, road: (86, 655.5), (316, 655.5), feet: (108.12, 655.5), (264.48, 655.5)),
        Stand(.screen402, .care, road: (86, 655.5), (316, 610.7925), feet: (108.12, 651.2003), (264.48, 620.807)),
        Stand(.screen402, .recover, road: (86, 655.5), (316, 580.7685), feet: (108.12, 648.3128), (264.48, 597.5083)),
        Stand(.screen375, .go, road: (80.2239, 454.4497), (294.7761, 477), feet: (86.3021, 455.0885), (266.2611, 474.0029)),
        Stand(.screen375, .steady, road: (80.2239, 477), (294.7761, 477), feet: (86.3021, 477), (266.2611, 477)),
        Stand(.screen375, .care, road: (80.2239, 477), (294.7761, 435.2953), feet: (86.3021, 475.8185), (266.2611, 440.838)),
        Stand(.screen375, .recover, road: (80.2239, 477), (267.0312, 416.3026), feet: (86.3021, 475.0251), (266.2611, 416.5529)),
        Stand(.screen390, .go, road: (83.4328, 602.5476), (306.5672, 626), feet: (104.958, 604.81), (256.6512, 620.7536)),
        Stand(.screen390, .steady, road: (83.4328, 626), (306.5672, 626), feet: (104.958, 626), (256.6512, 626)),
        Stand(.screen390, .care, road: (83.4328, 626), (306.5672, 582.6271), feet: (104.958, 621.8159), (256.6512, 592.3298)),
        Stand(.screen390, .recover, road: (83.4328, 626), (306.5672, 553.4993), feet: (104.958, 619.0061), (256.6512, 569.718)),
        Stand(.screen440, .go, road: (94.1294, 690.5409), (345.8706, 717), feet: (116.7628, 692.9198), (291.0788, 711.2411)),
        Stand(.screen440, .steady, road: (94.1294, 717), (345.8706, 717), feet: (116.7628, 717), (291.0788, 717)),
        Stand(.screen440, .care, road: (94.1294, 717), (345.8706, 668.0664), feet: (116.7628, 712.6005), (291.0788, 678.7169)),
        Stand(.screen440, .recover, road: (94.1294, 717), (345.8706, 635.2043), feet: (116.7628, 709.6459), (291.0788, 653.0072)),
    ]

    @Test("He stands where he stood: the road's two ends, his place on it, his size and the bend of his ground are what they were, in every picture and on every slope")
    func heStandsWhereHeStood() {
        #expect(Self.before.count == Picture.allCases.count * SlopeTier.allCases.count)
        for stand in Self.before {
            let seen = "\(stand.picture) \(stand.slope)"
            let layout = stand.picture.layout(stand.slope)
            #expect(isApproximatelyEqual(layout.groundStart, stand.start, tolerance: 0.001), "\(seen): the road starts at \(layout.groundStart)")
            #expect(isApproximatelyEqual(layout.groundEnd, stand.end, tolerance: 0.001), "\(seen): the road ends at \(layout.groundEnd)")
            for step in 0...4 {
                let u = Double(step) / 4
                let share = CGFloat(u)
                let was = CGPoint(
                    x: stand.first.x + (stand.last.x - stand.first.x) * share, y: stand.first.y + (stand.last.y - stand.first.y) * share
                )
                let foot: CGPoint = layout.groundPoint(at: u)
                #expect(isApproximatelyEqual(foot, was, tolerance: 0.001), "\(seen) u = \(u): he stands at \(foot), he stood at \(was)")
                let frame: CGRect = layout.figureFrame(at: u)
                #expect(isApproximatelyEqual(CGPoint(x: frame.midX, y: frame.maxY), foot, tolerance: 1e-9), "\(seen) u = \(u)")
            }
            #expect(isApproximatelyEqual(Double(layout.figureHeight), stand.picture.heightBefore, tolerance: 0.001), "\(seen)")
            let gradient: CGFloat = (stand.end.y - stand.start.y) / (stand.end.x - stand.start.x)
            #expect(isApproximatelyEqual(Double(layout.figureShear), Double(gradient), tolerance: 1e-5), "\(seen): \(layout.figureShear)")
        }
    }
}

import SwiftUI
import UIKit

enum LRScenery: String, Sendable {
    case cape = "Cape"
    var title: String { "海岬灯塔" }
}

struct LRPlate: View {
    let route: LRScenery
    let medium: Bool
    var body: some View {
        let key = "LRScenery" + route.rawValue + (medium ? "Medium" : "Small")
        if let file = Bundle.main.path(forResource: key, ofType: "jpg"),
           let bitmap = UIImage(contentsOfFile: file)?.cgImage {
            Image(decorative: bitmap, scale: 3)
                .resizable().interpolation(.high)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Color(red: 0.92, green: 0.91, blue: 0.83)
        }
    }
}

struct LRSceneryActor: View {
    let route: LRScenery
    let medium: Bool
    let moving: Bool
    let date: Date
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            let bounds = proxy.size
            // Keep all the moving layers in one 560 by 166 glyph, aligned to the lower edge.
            let unit = max(bounds.height / 240, bounds.width / 528)
            let size = CGSize(width: unit * 560, height: unit * 166)
            let scale = max(displayScale, 1)
            let x = ((bounds.width * 0.424 - unit * 245) * scale).rounded() / scale
            Group {
                if moving && LRInk.ready {
                    LRSceneryWalk(date: date, size: size)
                } else if let file = Bundle.main.path(forResource: "LRSceneryStill", ofType: "png"),
                          let bitmap = UIImage(contentsOfFile: file)?.cgImage {
                    Image(decorative: bitmap, scale: 2).resizable().interpolation(.high)
                } else {
                    Image(systemName: "figure.walk").resizable().scaledToFit()
                }
            }
            .frame(width: size.width, height: size.height)
            .offset(x: x, y: bounds.height - size.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

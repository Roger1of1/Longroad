import SwiftUI
import UIKit

// A self-contained App scene. The widget extension has no dependency on Canvas or TimelineView.
private struct JourneyFrames {
    let bay: Image
    let dunes: Image
    let path: Image
    let bank: Image
    let walk: [Image]
    let rest: [Image]

    init() {
        func frame(_ name: String, _ ext: String = "png") -> Image {
            guard let path = Bundle.main.path(forResource: name, ofType: ext),
                  let image = UIImage(contentsOfFile: path)?.cgImage else { return Image(systemName: "photo") }
            return Image(decorative: image, scale: 1).interpolation(.high)
        }
        bay = frame("bay", "jpg")
        dunes = frame("dunes")
        path = frame("path")
        bank = frame("bank")
        walk = (0..<15).map { frame("walk" + String($0)) }
        rest = (0..<8).map { frame("rest" + String($0)) }
    }
}

struct CoastalWalk: View {
    let seconds: Double
    private static let frames = JourneyFrames()

    var body: some View {
        Canvas { context, size in
            guard size.height > 0, size.width > 0 else { return }
            let art = Self.frames
            let scale = size.height / 1000
            let w = size.width / scale
            context.scaleBy(x: scale, y: scale)
            let time = min(12.0, max(0.0, seconds))
            let t = min(10.5, max(0.0, time - 0.55))
            let remaining = 10.5 - t
            let cycles = t < 0.5 ? t * t : (t >= 10 ? 10 - remaining * remaining : t - 0.25)
            let distance = 187 * cycles
            let lead = 60 * (1 - exp(-distance / 60))
            let camera = CGFloat(distance - lead)
            let x = 0.435 * w - 60 + CGFloat(lead)
            let y: CGFloat = 723
            let lighthouse = w * 0.86 - camera * 0.061
            context.draw(art.bay, in: CGRect(x: lighthouse - 1522.0 / 724.0 * 857.0,
                                              y: 0, width: 2571, height: 857))
            func strip(_ picture: Image, _ width: CGFloat, _ height: CGFloat, _ top: CGFloat,
                       _ shift: CGFloat, _ ctx: inout GraphicsContext) {
                var start = -shift.truncatingRemainder(dividingBy: width)
                while start < w {
                    ctx.draw(picture, in: CGRect(x: start, y: top, width: width + 0.3, height: height))
                    start += width
                }
            }
            strip(art.dunes, 967, 148, 555, 236 + 0.29 * camera, &context)
            strip(art.path, 1380, 132, y - 61, camera + 14, &context)
            context.fill(Path(ellipseIn: CGRect(x: x - 50, y: y - 4, width: 112, height: 11)),
                         with: .color(Color.brown.opacity(0.22)))
            if t > 0.06 && t < 10.44 {
                let i = (Int((cycles * 15).rounded()) + 3) % 15
                context.draw(art.walk[i], in: CGRect(x: x - 60.8, y: y - 282.4, width: 136.8, height: 286.8))
            } else {
                let i = [0,1,2,3,4,5,6,7,7,6,5,4,3,2,1][Int(time * 15) % 15]
                context.draw(art.rest[i], in: CGRect(x: x - 36.8, y: y - 283.2, width: 72.8, height: 286))
            }
            strip(art.bank, 1547, 300, y - 18, 25 + 1.18 * camera, &context)
        }
        .clipped()
        .accessibilityLabel("一位穿黄色风衣、戴红围巾的旅人沿海岸向右走，远处有一座灯塔。")
    }
}

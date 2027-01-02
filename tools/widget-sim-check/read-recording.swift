// What a recording of the simulator's screen holds of the widgets on it (2 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md, section 8).
// tools/widget-sim-check.sh compiles it on the Mac, whose own AVFoundation reads the movie that record.py made; recording.py, which knows what ought to
// be on the screen, judges what comes of it. Nothing is installed for it.
//
//     read-recording MOVIE PREFIX SCREEN_WIDTH_PT --rect TAG X Y W H ... [--pulse TAG X Y W H ...] [--window FROM TO ...]
//
// For each widget (--rect, in points) the pictures in which it looks different from the one before, one pixel a point, each pixel the mean of those it
// covers: PREFIX-TAG.rgb, one after another, rows from the top, three bytes a pixel. With --window only what was recorded between FROM and TO (seconds of
// the movie) is kept, and the first picture of each window always. Of a --pulse only when it changed is kept: whether anything on the screen went on while
// a widget stood still. PREFIX.json says when each of these pictures came (seconds of the movie), and when the movie's own pictures did.

import AVFoundation
import Foundation

/// A point of a widget counts as changed where one of its colours is this much off (of 255): what the movie's own compression does is less.
let levels = 12
/// So many points make another picture.
let points = 3

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("read-recording: \(words)\n".utf8))
    exit(1)
}

/// One widget on the screen and what was seen of it.
final class Widget {
    let tag: String
    let x: Double
    let y: Double
    let wide: Int
    let high: Int
    let file: FileHandle?
    var times: [Double] = []
    private var last: [UInt8]
    private var now: [UInt8]
    private var wasInside = false

    init(tag: String, _ numbers: [Double], file: FileHandle?) {
        self.tag = tag
        self.x = numbers[0]
        self.y = numbers[1]
        self.wide = Int(numbers[2])
        self.high = Int(numbers[3])
        self.file = file
        self.last = [UInt8](repeating: 0, count: wide * high * 3)
        self.now = last
    }

    /// A picture of the screen: `bytes` blue, green, red and one more a pixel. `inside`: whether it lies in a window.
    func see(_ bytes: UnsafePointer<UInt8>, rowBytes: Int, width: Int, height: Int, scale: Double, at time: Double, inside: Bool) {
        defer { wasInside = inside }
        guard inside else { return }
        let columns: [Int] = (0...wide).map { min(max(Int(((x + Double($0)) * scale).rounded()), 0), width) }
        let rows: [Int] = (0...high).map { min(max(Int(((y + Double($0)) * scale).rounded()), 0), height) }
        var changed = 0
        var at = 0
        for row in 0..<high {
            for column in 0..<wide {
                var blue = 0, green = 0, red = 0
                var line: Int = rows[row]
                while line < rows[row + 1] {
                    var pixel: Int = line * rowBytes + columns[column] * 4
                    let end: Int = line * rowBytes + columns[column + 1] * 4
                    while pixel < end {
                        blue += Int(bytes[pixel])
                        green += Int(bytes[pixel + 1])
                        red += Int(bytes[pixel + 2])
                        pixel += 4
                    }
                    line += 1
                }
                let count: Int = max((rows[row + 1] - rows[row]) * (columns[column + 1] - columns[column]), 1)
                now[at] = UInt8(red / count)
                now[at + 1] = UInt8(green / count)
                now[at + 2] = UInt8(blue / count)
                let off: Int = max(
                    abs(Int(now[at]) - Int(last[at])), abs(Int(now[at + 1]) - Int(last[at + 1])), abs(Int(now[at + 2]) - Int(last[at + 2]))
                )
                if off > levels { changed += 1 }
                at += 3
            }
        }
        guard changed >= points || !wasInside else { return }
        times.append(time)
        swap(&last, &now)
        file?.write(Data(last))
    }
}

/// What PREFIX.json holds.
struct Found: Encodable {
    struct Rect: Encodable {
        let w: Int
        let h: Int
        let times: [Double]
    }

    let width: Int
    let height: Int
    let scale: Double
    /// When each picture of the movie came.
    let frames: [Double]
    let rects: [String: Rect]
}

var words: [String] = Array(CommandLine.arguments.dropFirst())
guard words.count >= 3, let screen = Double(words[2]), screen > 0 else { fail("usage: MOVIE PREFIX SCREEN_WIDTH_PT --rect TAG X Y W H ...") }
let movie: String = words[0]
let prefix: String = words[1]
words.removeFirst(3)
var widgets: [Widget] = []
var windows: [ClosedRange<Double>] = []
while let word = words.first {
    switch word {
    case "--rect", "--pulse":
        let numbers: [Double] = words.dropFirst(2).prefix(4).compactMap { Double($0) }
        guard words.count >= 6, numbers.count == 4, numbers[2] >= 1, numbers[3] >= 1 else { fail("\(word) takes TAG X Y W H") }
        let tag: String = words[1]
        var file: FileHandle?
        if word == "--rect" {
            let path = "\(prefix)-\(tag).rgb"
            guard FileManager.default.createFile(atPath: path, contents: nil), let made = FileHandle(forWritingAtPath: path) else { fail("cannot write \(path)") }
            file = made
        }
        widgets.append(Widget(tag: tag, numbers, file: file))
        words.removeFirst(6)
    case "--window":
        let numbers: [Double] = words.dropFirst().prefix(2).compactMap { Double($0) }
        guard numbers.count == 2, numbers[0] <= numbers[1] else { fail("--window takes FROM TO") }
        windows.append(numbers[0]...numbers[1])
        words.removeFirst(3)
    default:
        fail("what is \(word)?")
    }
}

let asset = AVURLAsset(url: URL(fileURLWithPath: movie))
guard let track = try await asset.loadTracks(withMediaType: .video).first else { fail("\(movie) has no pictures") }
let reader = try AVAssetReader(asset: asset)
let asBytes: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)]
let output = AVAssetReaderTrackOutput(track: track, outputSettings: asBytes)
output.alwaysCopiesSampleData = false
reader.add(output)
if let first = windows.map(\.lowerBound).min(), let last = windows.map(\.upperBound).max() {
    let from = CMTime(seconds: max(first, 0), preferredTimescale: 600)
    reader.timeRange = CMTimeRange(start: from, end: CMTime(seconds: last, preferredTimescale: 600))
}
guard reader.startReading() else { fail("\(movie) cannot be read: \(String(describing: reader.error))") }

var frames: [Double] = []
var size: (width: Int, height: Int) = (0, 0)
while let sample = output.copyNextSampleBuffer() {
    guard let picture = CMSampleBufferGetImageBuffer(sample) else { continue }
    let time: Double = CMSampleBufferGetPresentationTimeStamp(sample).seconds
    frames.append((time * 1000).rounded() / 1000)
    let isInside: Bool = windows.isEmpty || windows.contains { $0.contains(time) }
    CVPixelBufferLockBaseAddress(picture, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(picture, .readOnly) }
    size = (CVPixelBufferGetWidth(picture), CVPixelBufferGetHeight(picture))
    guard let base = CVPixelBufferGetBaseAddress(picture) else { continue }
    let bytes: UnsafePointer<UInt8> = UnsafePointer(base.assumingMemoryBound(to: UInt8.self))
    for widget in widgets {
        widget.see(
            bytes, rowBytes: CVPixelBufferGetBytesPerRow(picture), width: size.width, height: size.height, scale: Double(size.width) / screen,
            at: frames[frames.count - 1], inside: isInside || widget.file == nil
        )
    }
}
guard reader.status == .completed, !frames.isEmpty else { fail("\(movie) was read to \(frames.last ?? 0) s: \(String(describing: reader.error))") }

var rects: [String: Found.Rect] = [:]
for widget in widgets {
    try widget.file?.close()
    rects[widget.tag] = Found.Rect(w: widget.wide, h: widget.high, times: widget.times)
}
let found = Found(width: size.width, height: size.height, scale: Double(size.width) / screen, frames: frames, rects: rects)
try JSONEncoder().encode(found).write(to: URL(fileURLWithPath: "\(prefix).json"))
let seen: String = widgets.map { "\($0.tag) \($0.times.count)" }.joined(separator: ", ")
print("\(frames.count) pictures in \(Int((frames[frames.count - 1]).rounded())) s; different ones: \(seen)")

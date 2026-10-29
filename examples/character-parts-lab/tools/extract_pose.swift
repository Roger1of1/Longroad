#!/usr/bin/env swift
// Reference video -> draft action clip, on a Mac (macOS 14 or later): tracks the body in a side-view video of a person acting a
// motion with Apple's Vision framework, maps the joints onto the figure's bones and writes a draft clip (clips/FORMAT.md) at
// 30 fps, smoothed and with keys reduced, to open in the action editor ("打开") and refine.
//
//   swift examples/character-parts-lab/tools/extract_pose.swift ~/Movies/sit.mov --name sit_down_draft
//
// Options: --out FILE (default ./<name>.json), --start SECONDS, --end SECONDS, --facing auto|left|right, --near auto|left|right
// (the body side towards the camera; default: the right side when facing right), --3d (decide the near side with the 3-D body pose
// instead), --calib SECONDS (the opening stretch where the person stands still, taken as the figure's stand; default 0.4),
// --min-confidence 0..1 (default 0.3), --raw FILE (also write the tracked joints, for `node tools/pose_map.js FILE`).
//
// Film from the side, the whole body in the frame, standing still for half a second before the motion. Build-time tool only:
// nothing here ships in the app. The mapping, filtering and key reduction are tools/pose_map.js, run here in JavaScriptCore after
// lab/rig.js, and tested on Linux by tools/test_pose_map.js; this file only reads the video and runs Vision.
import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import ImageIO
import JavaScriptCore
import simd
import Vision

struct Options {
    var input = ""
    var name = "draft"
    var out: String?
    var start: Double?
    var end: Double?
    var facing = "auto"
    var near = "auto"
    var use3D = false
    var calib = 0.4
    var minConfidence = 0.3
    var raw: String?
}

enum ToolError: Error, CustomStringConvertible {
    case usage(String)
    case video(String)
    case script(String)

    var description: String {
        switch self {
        case .usage(let s): return "usage: \(s)"
        case .video(let s): return "video: \(s)"
        case .script(let s): return "mapping: \(s)"
        }
    }
}

func parseOptions(_ args: [String]) throws -> Options {
    var o = Options()
    var i = 0
    func value() throws -> String {
        i += 1
        guard i < args.count else { throw ToolError.usage("\(args[i - 1]) needs a value") }
        return args[i]
    }
    while i < args.count {
        let a = args[i]
        switch a {
        case "--name": o.name = try value()
        case "--out": o.out = try value()
        case "--start": o.start = Double(try value())
        case "--end": o.end = Double(try value())
        case "--facing": o.facing = try value()
        case "--near": o.near = try value()
        case "--3d": o.use3D = true
        case "--calib": o.calib = Double(try value()) ?? 0.4
        case "--min-confidence": o.minConfidence = Double(try value()) ?? 0.3
        case "--raw": o.raw = try value()
        case "-h", "--help":
            throw ToolError.usage("swift extract_pose.swift VIDEO [--name NAME] [--out FILE] [--start S] [--end S] [--facing auto|left|right] [--near auto|left|right] [--3d] [--calib S] [--min-confidence C] [--raw FILE]")
        default:
            if a.hasPrefix("--") { throw ToolError.usage("unknown option \(a)") }
            o.input = a
        }
        i += 1
    }
    if o.input.isEmpty { throw ToolError.usage("swift extract_pose.swift VIDEO [--name NAME] (see the header of the script)") }
    guard o.name.range(of: "^[a-z][a-z0-9_]*$", options: .regularExpression) != nil else {
        throw ToolError.usage("--name must be lower_snake_case")
    }
    return o
}

// The video's display orientation, from the track's preferred transform (an iPhone films portrait as a rotated landscape buffer)
func orientation(of t: CGAffineTransform) -> CGImagePropertyOrientation {
    if t.a == 0 && t.b == 1 && t.c == -1 && t.d == 0 { return .right }
    if t.a == 0 && t.b == -1 && t.c == 1 && t.d == 0 { return .left }
    if t.a == -1 && t.b == 0 && t.c == 0 && t.d == -1 { return .down }
    return .up
}

struct Tracked {
    var width = 0.0
    var height = 0.0
    var frames: [[String: Any]] = []
    /// Votes from the 3-D body pose: + when the right shoulder is nearer the camera, - when the left is
    var nearVotes = 0
}

func track(_ o: Options) async throws -> Tracked {
    let url = URL(fileURLWithPath: (o.input as NSString).expandingTildeInPath)
    guard FileManager.default.fileExists(atPath: url.path) else { throw ToolError.video("no file at \(url.path)") }
    let asset = AVURLAsset(url: url)
    guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first else { throw ToolError.video("no video track") }
    let (size, transform, rate) = try await videoTrack.load(.naturalSize, .preferredTransform, .nominalFrameRate)
    let orient = orientation(of: transform)
    let turned = orient == .left || orient == .right
    var result = Tracked()
    result.width = Double(turned ? size.height : size.width)
    result.height = Double(turned ? size.width : size.height)

    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    output.alwaysCopiesSampleData = false
    reader.add(output)
    if o.start != nil || o.end != nil {
        let from = CMTime(seconds: o.start ?? 0, preferredTimescale: 600)
        let to = o.end.map { CMTime(seconds: $0, preferredTimescale: 600) } ?? .positiveInfinity
        reader.timeRange = CMTimeRange(start: from, end: to)
    }
    guard reader.startReading() else { throw ToolError.video(reader.error?.localizedDescription ?? "cannot read") }
    FileHandle.standardError.write("Tracking \(url.lastPathComponent): \(Int(result.width))×\(Int(result.height)), \(rate) fps\n".data(using: .utf8)!)

    // Vision's 2-D joints, under the names tools/pose_map.js reads
    let jointNames: [(VNHumanBodyPoseObservation.JointName, String)] = [
        (.nose, "nose"), (.leftEye, "leftEye"), (.rightEye, "rightEye"), (.leftEar, "leftEar"), (.rightEar, "rightEar"),
        (.neck, "neck"), (.leftShoulder, "leftShoulder"), (.rightShoulder, "rightShoulder"), (.leftElbow, "leftElbow"),
        (.rightElbow, "rightElbow"), (.leftWrist, "leftWrist"), (.rightWrist, "rightWrist"), (.root, "root"), (.leftHip, "leftHip"),
        (.rightHip, "rightHip"), (.leftKnee, "leftKnee"), (.rightKnee, "rightKnee"), (.leftAnkle, "leftAnkle"), (.rightAnkle, "rightAnkle"),
    ]
    var firstTime: Double?
    var count = 0
    while let sample = output.copyNextSampleBuffer() {
        guard let pixels = CMSampleBufferGetImageBuffer(sample) else { continue }
        let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        if firstTime == nil { firstTime = time }
        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: orient, options: [:])
        let request = VNDetectHumanBodyPoseRequest()
        try handler.perform([request])
        var joints: [String: [Double]] = [:]
        // The most confident person in the frame
        if let body = (request.results ?? []).max(by: { $0.confidence < $1.confidence }) {
            let points = try body.recognizedPoints(.all)
            for (vision, name) in jointNames {
                if let p = points[vision], p.confidence > 0 {
                    joints[name] = [Double(p.location.x), Double(p.location.y), Double(p.confidence)]
                }
            }
        }
        result.frames.append(["t": time - (firstTime ?? time), "joints": joints])
        // The 3-D pose on every tenth frame: which shoulder is nearer the camera
        if o.use3D && count % 10 == 0 {
            if #available(macOS 14.0, *) {
                let request3D = VNDetectHumanBodyPose3DRequest()
                try handler.perform([request3D])
                if let body = request3D.results?.first {
                    let camera = body.cameraOriginMatrix.columns.3
                    let left = try body.recognizedPoint(.leftShoulder).position.columns.3
                    let right = try body.recognizedPoint(.rightShoulder).position.columns.3
                    let c = SIMD3<Float>(camera.x, camera.y, camera.z)
                    let dl = simd_distance(SIMD3<Float>(left.x, left.y, left.z), c)
                    let dr = simd_distance(SIMD3<Float>(right.x, right.y, right.z), c)
                    result.nearVotes += dr < dl ? 1 : -1
                }
            }
        }
        count += 1
        if count % 30 == 0 { FileHandle.standardError.write("  \(count) frames\n".data(using: .utf8)!) }
    }
    if reader.status == .failed { throw ToolError.video(reader.error?.localizedDescription ?? "reading failed") }
    FileHandle.standardError.write("  \(count) frames tracked\n".data(using: .utf8)!)
    return result
}

// Runs tools/pose_map.js (after lab/rig.js) in JavaScriptCore and returns the draft clip's JSON
func mapToClip(_ tracked: Tracked, _ o: Options, lab: URL) throws -> String {
    let context: JSContext = JSContext()   // `init!` in the SDK: a non-optional binding unwraps it
    func run(_ source: String, _ label: String) throws -> JSValue? {
        let value = context.evaluateScript(source)
        if let exception = context.exception {
            context.exception = nil
            throw ToolError.script("\(label): \(exception.toString() ?? "error")")
        }
        return value
    }
    func text(_ path: String) throws -> String { try String(contentsOf: lab.appendingPathComponent(path), encoding: .utf8) }
    _ = try run(try text("lab/rig.js"), "lab/rig.js")
    _ = try run(try text("tools/pose_map.js"), "tools/pose_map.js")
    let video = try JSONSerialization.data(withJSONObject: ["width": tracked.width, "height": tracked.height, "frames": tracked.frames])
    var near = o.near
    if o.use3D && near == "auto" && tracked.nearVotes != 0 { near = tracked.nearVotes > 0 ? "right" : "left" }
    let options: [String: Any] = ["name": o.name, "facing": o.facing, "near": near, "calib": o.calib, "minConfidence": o.minConfidence,
                                  "source": URL(fileURLWithPath: o.input).lastPathComponent]
    context.setObject(String(decoding: video, as: UTF8.self), forKeyedSubscript: "VIDEO_JSON" as NSString)
    context.setObject(String(decoding: try JSONSerialization.data(withJSONObject: options), as: UTF8.self), forKeyedSubscript: "OPTIONS_JSON" as NSString)
    context.setObject(try text("art/parts.json"), forKeyedSubscript: "PARTS_JSON" as NSString)
    context.setObject(try text("art/landmarks.json"), forKeyedSubscript: "LANDMARKS_JSON" as NSString)
    context.setObject(try text("walk-variants.json"), forKeyedSubscript: "WALKS_JSON" as NSString)
    let script = """
        JSON.stringify(PoseMap.posesToClip(JSON.parse(VIDEO_JSON), JSON.parse(OPTIONS_JSON),
          { ART: { parts: JSON.parse(PARTS_JSON).parts, landmarks: JSON.parse(LANDMARKS_JSON) }, WALKS: JSON.parse(WALKS_JSON) }), null, 1)
        """
    guard let json = try run(script, "posesToClip")?.toString(), json != "undefined" else { throw ToolError.script("no clip") }
    return json + "\n"
}

func main() async -> Int32 {
    do {
        let o = try parseOptions(Array(CommandLine.arguments.dropFirst()))
        // examples/character-parts-lab, from this file's own path
        let lab = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let tracked = try await track(o)
        if let raw = o.raw {
            let data = try JSONSerialization.data(withJSONObject: ["width": tracked.width, "height": tracked.height, "frames": tracked.frames], options: [.prettyPrinted])
            try data.write(to: URL(fileURLWithPath: raw))
            FileHandle.standardError.write("Joints written to \(raw)\n".data(using: .utf8)!)
        }
        let clip = try mapToClip(tracked, o, lab: lab)
        let out = URL(fileURLWithPath: o.out ?? "\(o.name).json")
        try clip.write(to: out, atomically: true, encoding: .utf8)
        print("Draft clip written to \(out.path). Open it in the action editor (打开) to refine it.")
        return 0
    } catch {
        FileHandle.standardError.write("extract_pose: \(error)\n".data(using: .utf8)!)
        return 1
    }
}

exit(await main())

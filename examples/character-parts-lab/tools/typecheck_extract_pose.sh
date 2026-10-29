#!/bin/bash
# Type-checks tools/extract_pose.swift on Linux against hand-written stand-ins for the Apple frameworks it uses (AVFoundation,
# CoreMedia, CoreVideo, ImageIO, JavaScriptCore, simd, Vision), in Swift 5 and Swift 6 language modes. The stand-ins copy the
# macOS 14/15 SDK signatures the script calls; they show the script is consistent with them, not that the SDK matches. The Mac
# run is the real test.
#   examples/character-parts-lab/tools/typecheck_extract_pose.sh      # needs the Linux Swift toolchain (tools/linux-check/setup-swift.sh)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SWIFTC="${SWIFTC:-/opt/swift-root/usr/bin/swiftc}"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
cd "$WORK"
OUT=mods; mkdir -p $OUT
cat > CoreGraphics.swift <<'EOF'
@_exported import Foundation
public struct CGAffineTransform: Sendable, Equatable {
  public var a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat
  public init(a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat) { self.a = a; self.b = b; self.c = c; self.d = d; self.tx = tx; self.ty = ty }
  public static let identity = CGAffineTransform(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)
}
EOF
cat > CoreMedia.swift <<'EOF'
@_exported import CoreGraphics
public struct CMTime: Sendable, Equatable {
  public init(seconds: Double, preferredTimescale: Int32) { self.seconds = seconds }
  public var seconds: Double
  public static let positiveInfinity = CMTime(seconds: .infinity, preferredTimescale: 1)
  public static let zero = CMTime(seconds: 0, preferredTimescale: 1)
}
public struct CMTimeRange: Sendable { public init(start: CMTime, end: CMTime) {}; public init(start: CMTime, duration: CMTime) {} }
public final class CMSampleBuffer {}
public typealias CVImageBuffer = CVBuffer
public class CVBuffer {}
public typealias CVPixelBuffer = CVImageBuffer
public func CMSampleBufferGetImageBuffer(_ sbuf: CMSampleBuffer) -> CVImageBuffer? { nil }
public func CMSampleBufferGetPresentationTimeStamp(_ sbuf: CMSampleBuffer) -> CMTime { .zero }
EOF
cat > CoreVideo.swift <<'EOF'
@_exported import CoreMedia
public let kCVPixelBufferPixelFormatTypeKey: CFString = "PixelFormatType" as CFString
public let kCVPixelFormatType_32BGRA: OSType = 0x42475241
public typealias OSType = UInt32
#if os(Linux)
public typealias CFString = NSString
#endif
EOF
cat > ImageIO.swift <<'EOF'
public enum CGImagePropertyOrientation: UInt32, Sendable { case up = 1, upMirrored, down, downMirrored, leftMirrored, right, rightMirrored, left }
EOF
cat > AVFoundation.swift <<'EOF'
@_exported import CoreMedia
@_exported import CoreVideo
public struct AVMediaType: RawRepresentable, Sendable, Hashable { public var rawValue: String; public init(rawValue: String) { self.rawValue = rawValue }; public static let video = AVMediaType(rawValue: "vide") }
public class AVAsset: @unchecked Sendable {
  public func loadTracks(withMediaType mediaType: AVMediaType) async throws -> [AVAssetTrack] { [] }
}
public class AVURLAsset: AVAsset, @unchecked Sendable { public init(url URL: URL, options: [String: Any]? = nil) {} }
public class AVAsyncProperty<Root, Value>: @unchecked Sendable {}
public class AVAssetTrack: @unchecked Sendable {
  public func load<each T>(_ properties: repeat AVAsyncProperty<AVAssetTrack, each T>) async throws -> (repeat each T) { fatalError() }
}
extension AVAsyncProperty where Root == AVAssetTrack, Value == CGSize { public static var naturalSize: AVAsyncProperty<AVAssetTrack, CGSize> { .init() } }
extension AVAsyncProperty where Root == AVAssetTrack, Value == CGAffineTransform { public static var preferredTransform: AVAsyncProperty<AVAssetTrack, CGAffineTransform> { .init() } }
extension AVAsyncProperty where Root == AVAssetTrack, Value == Float { public static var nominalFrameRate: AVAsyncProperty<AVAssetTrack, Float> { .init() } }
public class AVAssetReaderOutput { public var alwaysCopiesSampleData: Bool = true; public func copyNextSampleBuffer() -> CMSampleBuffer? { nil } }
public class AVAssetReaderTrackOutput: AVAssetReaderOutput { public init(track: AVAssetTrack, outputSettings: [String: Any]?) {} }
public class AVAssetReader {
  public enum Status: Int, Sendable { case unknown, reading, completed, failed, cancelled }
  public init(asset: AVAsset) throws {}
  public func add(_ output: AVAssetReaderOutput) {}
  public var timeRange: CMTimeRange = CMTimeRange(start: .zero, end: .positiveInfinity)
  public func startReading() -> Bool { true }
  public var status: Status { .unknown }
  public var error: (any Error)? { nil }
}
EOF
cat > simd.swift <<'EOF'
public struct simd_float4x4: Sendable { public var columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) }
public func simd_distance(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float { 0 }
EOF
cat > Vision.swift <<'EOF'
@_exported import CoreVideo
@_exported import ImageIO
@_exported import simd
public typealias VNConfidence = Float
open class VNObservation: NSObject { open var confidence: VNConfidence { 0 } }
open class VNPoint: NSObject { open var location: CGPoint { .zero } }
open class VNDetectedPoint: VNPoint { open var confidence: VNConfidence { 0 } }
open class VNRecognizedPoint: VNDetectedPoint {}
open class VNRequest: NSObject {}
open class VNImageBasedRequest: VNRequest {}
open class VNRecognizedPointsObservation: VNObservation {}
open class VNHumanBodyPoseObservation: VNRecognizedPointsObservation {
  public struct JointName: Hashable, RawRepresentable, Sendable {
    public var rawValue: String; public init(rawValue: String) { self.rawValue = rawValue }
    public static let nose = JointName(rawValue: "a"), leftEye = JointName(rawValue: "b"), rightEye = JointName(rawValue: "c"), leftEar = JointName(rawValue: "d"), rightEar = JointName(rawValue: "e"), neck = JointName(rawValue: "f"), leftShoulder = JointName(rawValue: "g"), rightShoulder = JointName(rawValue: "h"), leftElbow = JointName(rawValue: "i"), rightElbow = JointName(rawValue: "j"), leftWrist = JointName(rawValue: "k"), rightWrist = JointName(rawValue: "l"), root = JointName(rawValue: "m"), leftHip = JointName(rawValue: "n"), rightHip = JointName(rawValue: "o"), leftKnee = JointName(rawValue: "p"), rightKnee = JointName(rawValue: "q"), leftAnkle = JointName(rawValue: "r"), rightAnkle = JointName(rawValue: "s")
  }
  public struct JointsGroupName: Hashable, RawRepresentable, Sendable { public var rawValue: String; public init(rawValue: String) { self.rawValue = rawValue }; public static let all = JointsGroupName(rawValue: "all") }
  open func recognizedPoints(_ jointsGroupName: JointsGroupName) throws -> [JointName: VNRecognizedPoint] { [:] }
}
open class VNDetectHumanBodyPoseRequest: VNImageBasedRequest { public override init() {}; open var results: [VNHumanBodyPoseObservation]? { nil } }
open class VNRecognizedPoint3D: NSObject { open var position: simd_float4x4 { fatalError() } }
open class VNHumanBodyRecognizedPoint3D: VNRecognizedPoint3D {}
@available(macOS 14.0, *)
open class VNHumanBodyPose3DObservation: VNObservation {
  public struct JointName: Hashable, RawRepresentable, Sendable { public var rawValue: String; public init(rawValue: String) { self.rawValue = rawValue }; public static let leftShoulder = JointName(rawValue: "ls"), rightShoulder = JointName(rawValue: "rs") }
  open var cameraOriginMatrix: simd_float4x4 { fatalError() }
  open func recognizedPoint(_ jointName: JointName) throws -> VNHumanBodyRecognizedPoint3D { fatalError() }
}
@available(macOS 14.0, *)
open class VNDetectHumanBodyPose3DRequest: VNImageBasedRequest { public override init() {}; open var results: [VNHumanBodyPose3DObservation]? { nil } }
open class VNImageRequestHandler: NSObject {
  public init(cvPixelBuffer pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation, options: [String: Any] = [:]) {}
  open func perform(_ requests: [VNRequest]) throws {}
}
EOF
cat > JavaScriptCore.swift <<'EOF'
@_exported import Foundation
open class JSValue: NSObject { open func toString() -> String! { "" } }
open class JSContext: NSObject {
  public override init() {}
  open func evaluateScript(_ script: String!) -> JSValue! { nil }
  open var exception: JSValue!
  open func setObject(_ object: Any!, forKeyedSubscript key: (NSCopying & NSObjectProtocol)!) {}
}
EOF
for m in CoreGraphics ImageIO simd; do $SWIFTC -parse-as-library -emit-module -module-name $m -I $OUT -o $OUT/$m.swiftmodule $m.swift; done
for m in CoreMedia CoreVideo AVFoundation Vision JavaScriptCore; do $SWIFTC -parse-as-library -emit-module -module-name $m -I $OUT -o $OUT/$m.swiftmodule $m.swift; done
SCRIPT="$HERE/extract_pose.swift"
grep -v '^#!' "$SCRIPT" > script_main.swift
for mode in 5 6; do
  echo "== Swift $mode language mode"
  $SWIFTC -typecheck -swift-version $mode -I $OUT script_main.swift && echo "clean"
done

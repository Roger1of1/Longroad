// A stand-in for the part of the Mac's AVFoundation that read-recording.swift uses, so that test_recording.py can compile and run that tool on Linux.
// Its "movies" are made by the test: a line "WIDTH HEIGHT PICTURES", then for each picture a line with its time in seconds and its bytes, four a pixel
// (blue, green, red and one more). Every declaration is written as the SDK has it.
import Foundation

public struct CMTime: Sendable {
    public let seconds: Double
    public init(seconds: Double, preferredTimescale: Int32) { self.seconds = seconds }
}

public struct CMTimeRange: Sendable {
    public let start: CMTime
    public let end: CMTime
    public init(start: CMTime, end: CMTime) { (self.start, self.end) = (start, end) }
}

public final class CVBuffer {
    let bytes: UnsafeMutableRawPointer
    let width: Int
    let height: Int
    init(_ data: Data, width: Int, height: Int) {
        bytes = UnsafeMutableRawPointer.allocate(byteCount: data.count, alignment: 16)
        data.copyBytes(to: UnsafeMutableRawBufferPointer(start: bytes, count: data.count))
        (self.width, self.height) = (width, height)
    }
    deinit { bytes.deallocate() }
}

public typealias CVImageBuffer = CVBuffer
public typealias CVPixelBuffer = CVBuffer
public struct CVPixelBufferLockFlags: OptionSet, Sendable {
    public let rawValue: UInt64
    public init(rawValue: UInt64) { self.rawValue = rawValue }
    public static let readOnly = CVPixelBufferLockFlags(rawValue: 1)
}
public let kCVPixelBufferPixelFormatTypeKey: String = "PixelFormatType"
public let kCVPixelFormatType_32BGRA: UInt32 = 0x4247_5241
@discardableResult
public func CVPixelBufferLockBaseAddress(_ buffer: CVPixelBuffer, _ flags: CVPixelBufferLockFlags) -> Int32 { 0 }
@discardableResult
public func CVPixelBufferUnlockBaseAddress(_ buffer: CVPixelBuffer, _ flags: CVPixelBufferLockFlags) -> Int32 { 0 }
public func CVPixelBufferGetBaseAddress(_ buffer: CVPixelBuffer) -> UnsafeMutableRawPointer? { buffer.bytes }
public func CVPixelBufferGetBytesPerRow(_ buffer: CVPixelBuffer) -> Int { buffer.width * 4 }
public func CVPixelBufferGetWidth(_ buffer: CVPixelBuffer) -> Int { buffer.width }
public func CVPixelBufferGetHeight(_ buffer: CVPixelBuffer) -> Int { buffer.height }

public final class CMSampleBuffer {
    let picture: CVBuffer
    let time: CMTime
    init(_ picture: CVBuffer, at time: CMTime) { (self.picture, self.time) = (picture, time) }
}

public func CMSampleBufferGetImageBuffer(_ sample: CMSampleBuffer) -> CVImageBuffer? { sample.picture }
public func CMSampleBufferGetPresentationTimeStamp(_ sample: CMSampleBuffer) -> CMTime { sample.time }

public struct AVMediaType: Equatable, Sendable {
    public static let video = AVMediaType()
}

public final class AVAssetTrack {}

public final class AVURLAsset {
    let data: Data
    public init(url: URL) { data = (try? Data(contentsOf: url)) ?? Data() }
    public func loadTracks(withMediaType mediaType: AVMediaType) async throws -> [AVAssetTrack] { data.isEmpty ? [] : [AVAssetTrack()] }
}

public final class AVAssetReaderTrackOutput {
    public var alwaysCopiesSampleData = true
    fileprivate var left: [CMSampleBuffer] = []
    fileprivate var ended: () -> Void = {}
    public init(track: AVAssetTrack, outputSettings: [String: Any]?) {}
    public func copyNextSampleBuffer() -> CMSampleBuffer? {
        guard !left.isEmpty else {
            ended()
            return nil
        }
        return left.removeFirst()
    }
}

public final class AVAssetReader {
    public enum Status: Int, Sendable { case unknown, reading, completed, failed, cancelled }
    public private(set) var status = Status.unknown
    public let error: (any Error)? = nil
    public var timeRange = CMTimeRange(start: CMTime(seconds: -.infinity, preferredTimescale: 1), end: CMTime(seconds: .infinity, preferredTimescale: 1))
    private var outputs: [AVAssetReaderTrackOutput] = []
    private let data: Data

    public init(asset: AVURLAsset) throws { data = asset.data }
    public func add(_ output: AVAssetReaderTrackOutput) { outputs.append(output) }

    public func startReading() -> Bool {
        var at = data.startIndex
        func line() -> [Double] {
            let end: Data.Index = data[at...].firstIndex(of: 10) ?? data.endIndex
            defer { at = end + 1 }
            return String(decoding: data[at..<end], as: UTF8.self).split(separator: " ").compactMap { Double($0) }
        }
        let head: [Double] = line()
        guard head.count == 3 else { return false }
        let (width, height): (Int, Int) = (Int(head[0]), Int(head[1]))
        for _ in 0..<Int(head[2]) {
            let time: Double = line()[0]
            let bytes: Data = data[at..<(at + width * height * 4)]
            at += bytes.count
            guard time >= timeRange.start.seconds, time < timeRange.end.seconds else { continue }
            outputs.first?.left.append(CMSampleBuffer(CVBuffer(bytes, width: width, height: height), at: CMTime(seconds: time, preferredTimescale: 600)))
        }
        status = .reading
        outputs.first?.ended = { [weak self] in self?.status = .completed }
        return true
    }
}

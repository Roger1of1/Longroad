@_exported import Foundation
public struct UTType: Hashable, Sendable {
    public static let data = UTType()
    public static let commaSeparatedText = UTType()
    public static let plainText = UTType()
    public static let json = UTType()
    public static let item = UTType()
    public init?(filenameExtension: String) { nil }
    init() {}
}

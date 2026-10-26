@_exported import Foundation
public typealias CFString = NSString
public final class CTFont {}
public func CTFontCreateWithName(_ name: CFString, _ size: CGFloat, _ matrix: UnsafePointer<Int>?) -> CTFont { CTFont() }
public func CTFontCopyPostScriptName(_ font: CTFont) -> CFString { "x" as NSString }

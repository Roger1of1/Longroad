@_exported import Foundation
public typealias CFString = NSString
public final class CTFont {}
public func CTFontCreateWithName(_ name: CFString, _ size: CGFloat, _ matrix: UnsafePointer<Int>?) -> CTFont { CTFont() }
public func CTFontCopyPostScriptName(_ font: CTFont) -> CFString { "x" as NSString }
// Font descriptors with OpenType features (Home's lining figures, `NotebookFont.LiningRole`).
public typealias CFDictionary = NSDictionary
public final class CTFontDescriptor {}
public let kCTFontNameAttribute: CFString = "NSFontNameAttribute"
public let kCTFontFeatureSettingsAttribute: CFString = "NSCTFontFeatureSettingsAttribute"
public let kCTFontOpenTypeFeatureTag: CFString = "CTFeatureOpenTypeTag"
public let kCTFontOpenTypeFeatureValue: CFString = "CTFeatureOpenTypeValue"
public func CTFontDescriptorCreateWithAttributes(_ attributes: CFDictionary) -> CTFontDescriptor { CTFontDescriptor() }
// A named fallback tried before the system's own (the Chinese titles, `NotebookFont.typeset`). CTFontDescriptor.h:
// `CTFontDescriptorRef CTFontDescriptorCreateWithNameAndSize(CFStringRef name, CGFloat size)` and
// `const CFStringRef kCTFontCascadeListAttribute`, both iOS 3.2 and later.
public let kCTFontCascadeListAttribute: CFString = "NSCTFontCascadeListAttribute"
public func CTFontDescriptorCreateWithNameAndSize(_ name: CFString, _ size: CGFloat) -> CTFontDescriptor { CTFontDescriptor() }
public func CTFontCreateWithFontDescriptor(_ descriptor: CTFontDescriptor, _ size: CGFloat, _ matrix: UnsafePointer<Int>?) -> CTFont {
    CTFont()
}

import Foundation

// Linux has no public CFGetTypeID / CFBooleanGetTypeID (CoreFoundation is internal to swift-corelibs-foundation). What the app asks with
// them is whether a JSON value is a boolean; there a boolean's NSNumber calls its type "c" (Objective-C's BOOL), and no number does.
func CFGetTypeID(_ cf: AnyObject?) -> UInt {
    guard let number = cf as? NSNumber, number.objCType.pointee == CChar(UInt8(ascii: "c")) else { return 0 }
    return CFBooleanGetTypeID()
}
func CFBooleanGetTypeID() -> UInt { 1 }

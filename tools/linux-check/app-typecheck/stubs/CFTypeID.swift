import Foundation

// Linux has no public CFGetTypeID / CFBooleanGetTypeID (CoreFoundation is internal to swift-corelibs-foundation).
func CFGetTypeID(_ cf: AnyObject?) -> UInt { 0 }
func CFBooleanGetTypeID() -> UInt { 1 }

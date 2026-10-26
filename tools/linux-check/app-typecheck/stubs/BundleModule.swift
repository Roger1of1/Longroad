import Foundation

// Stand-in for the SwiftPM-generated resource accessor (internal to the module, as in SwiftPM).
extension Bundle {
    static var module: Bundle { Bundle.main }
}

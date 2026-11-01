import Foundation
import os

/// The byte formats of the three columns that schema 5.0.0 stores as explicit `Data` (owner decision 10, research ST-1,
/// 1 November 2026): `DailySettlement.contextLabelsPayload`, `EngineStateRecord.meanPayload` and `.covariancePayload`.
///
/// Up to 4.0.0 these were Swift arrays (`[String]`, `[Double]`), which SwiftData maps to a transformable attribute of its own
/// choosing; iOS 26.1 changed that mapping once and left shipped apps unable to open their stores. From 5.0.0 the store holds
/// bytes whose format is Longroad's and is fixed here. The models keep typed accessors (`contextLabels`, `mean`, `covariance`),
/// so no caller sees the change, and these functions are the only place that reads or writes the bytes.
///
/// - **Strings** (the context labels): a JSON array of the strings in their stored order, UTF-8, as `JSONEncoder()` writes it:
///   `["TRAVEL","WEEKEND"]`. Order and duplicates are kept as given.
/// - **Doubles** (the legacy `mean` and `covariance`): each value's IEEE 754 binary64 bit pattern, 8 bytes, least significant
///   byte first, values in order. Signed zeros, infinities and NaN payloads come back bit for bit.
/// - **An empty array is zero bytes**, which is also the columns' default, so a row that never had a value and a row whose
///   array is empty read the same. (`[]` as JSON also decodes to an empty array.)
///
/// Every value round-trips bit for bit (`SchemaV5Tests` pins the bytes). Bytes that do not decode can only come from a damaged
/// file: they read as an empty array and log a fault (`com.longroad.app`, category `store`), since an accessor cannot throw.
/// The formats never change: a different encoding would be a new column in a new schema version.
enum ArrayColumnCoding {

    // MARK: - Strings

    /// `strings` as a JSON array; zero bytes for an empty array.
    static func data(fromStrings strings: [String]) -> Data {
        guard !strings.isEmpty else { return Data() }
        do {
            return try JSONEncoder().encode(strings)
        } catch {
            // Unreachable: encoding an array of strings cannot fail.
            fault("strings could not be encoded (\(strings.count) values)")
            return Data()
        }
    }

    /// The strings `data` holds; zero bytes read as an empty array.
    static func strings(from data: Data) -> [String] {
        guard !data.isEmpty else { return [] }
        do {
            return try JSONDecoder().decode([String].self, from: data)
        } catch {
            fault("a strings column of \(data.count) bytes is not a JSON array of strings")
            return []
        }
    }

    // MARK: - Doubles

    /// Each value's bit pattern, 8 bytes little-endian, in order; zero bytes for an empty array.
    static func data(fromDoubles doubles: [Double]) -> Data {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(doubles.count * 8)
        for value in doubles {
            let bits: UInt64 = value.bitPattern
            for shift in stride(from: 0, to: 64, by: 8) {
                bytes.append(UInt8(truncatingIfNeeded: bits >> shift))
            }
        }
        return Data(bytes)
    }

    /// The doubles `data` holds; zero bytes read as an empty array.
    static func doubles(from data: Data) -> [Double] {
        guard !data.isEmpty else { return [] }
        let bytes: [UInt8] = Array(data)
        guard bytes.count % 8 == 0 else {
            fault("a doubles column of \(bytes.count) bytes is not a whole number of 8-byte values")
            return []
        }
        var values: [Double] = []
        values.reserveCapacity(bytes.count / 8)
        var start = 0
        while start < bytes.count {
            var bits: UInt64 = 0
            for offset in 0..<8 {
                bits |= UInt64(bytes[start + offset]) << (8 * offset)
            }
            values.append(Double(bitPattern: bits))
            start += 8
        }
        return values
    }

    // MARK: - Failure

    /// Logged once per failed read; sizes only, never a value.
    private static func fault(_ message: String) {
        Logger(subsystem: "com.longroad.app", category: "store").fault("Array column: \(message, privacy: .public)")
    }
}

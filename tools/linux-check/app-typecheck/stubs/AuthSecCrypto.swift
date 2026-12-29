// Not compiled as one module: the build scripts split this file by the `// MODULE:` markers. Security, CryptoKit and CommonCrypto work
// (since 28 December 2026, for the tests that run on Linux, ../../app-tests): a keychain in memory, SHA-256, PBKDF2, AES-256-GCM.
// For tests only, never for a build.
// MODULE: Security
// Security stand-in that works: a keychain in memory (generic passwords by service and account), the system's random bytes.
import Foundation
public typealias OSStatus = Int32
public typealias CFString = NSString
public typealias CFDictionary = NSDictionary
public typealias CFTypeRef = AnyObject
public let errSecSuccess: OSStatus = 0
public let errSecItemNotFound: OSStatus = -25300
public let errSecDuplicateItem: OSStatus = -25299
public let errSecInteractionNotAllowed: OSStatus = -25308
public let errSecParam: OSStatus = -50
public let kSecClass: CFString = "class"
public let kSecClassGenericPassword: CFString = "genp"
public let kSecAttrService: CFString = "svce"
public let kSecAttrAccount: CFString = "acct"
public let kSecAttrAccessible: CFString = "pdmn"
public let kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly: CFString = "cku"
public let kSecAttrAccessibleAfterFirstUnlock: CFString = "ck"
public let kSecAttrAccessGroup: CFString = "agrp"
public let kSecAttrSynchronizable: CFString = "sync"
public let kSecValueData: CFString = "v_Data"
public let kSecReturnData: CFString = "r_Data"
public let kSecReturnAttributes: CFString = "r_Attributes"
public let kSecMatchLimit: CFString = "m_Limit"
public let kSecMatchLimitOne: CFString = "m_LimitOne"
public let kSecMatchLimitAll: CFString = "m_LimitAll"
public let kSecUseDataProtectionKeychain: CFString = "nleg"

private final class Keychain: @unchecked Sendable {
    static let shared = Keychain()
    let lock = NSLock()
    var items: [String: Data] = [:]
    static func text(_ dictionary: CFDictionary, _ key: CFString) -> String? {
        for (name, value) in dictionary where "\(name)" == key.description { return "\(value)" }
        return nil
    }
    static func data(_ dictionary: CFDictionary) -> Data? {
        for (name, value) in dictionary where "\(name)" == kSecValueData.description { return value as? Data ?? (value as? NSData).map { Data(referencing: $0) } }
        return nil
    }
    static func key(_ query: CFDictionary) -> String { "\(text(query, kSecAttrService) ?? "")\u{1}\(text(query, kSecAttrAccount) ?? "")" }
}
public func SecItemCopyMatching(_ query: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    Keychain.shared.lock.withLock {
        guard let data = Keychain.shared.items[Keychain.key(query)] else { return errSecItemNotFound }
        result?.pointee = data as NSData
        return errSecSuccess
    }
}
public func SecItemAdd(_ attributes: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    Keychain.shared.lock.withLock {
        let key = Keychain.key(attributes)
        guard Keychain.shared.items[key] == nil else { return errSecDuplicateItem }
        Keychain.shared.items[key] = Keychain.data(attributes) ?? Data()
        return errSecSuccess
    }
}
public func SecItemUpdate(_ query: CFDictionary, _ attributesToUpdate: CFDictionary) -> OSStatus {
    Keychain.shared.lock.withLock {
        let key = Keychain.key(query)
        guard Keychain.shared.items[key] != nil else { return errSecItemNotFound }
        if let data = Keychain.data(attributesToUpdate) { Keychain.shared.items[key] = data }
        return errSecSuccess
    }
}
public func SecItemDelete(_ query: CFDictionary) -> OSStatus {
    Keychain.shared.lock.withLock { Keychain.shared.items.removeValue(forKey: Keychain.key(query)) == nil ? errSecItemNotFound : errSecSuccess }
}
public func SecRandomCopyBytes(_ rnd: OpaquePointer?, _ count: Int, _ bytes: UnsafeMutableRawPointer) -> Int32 {
    var generator = SystemRandomNumberGenerator()
    for index in 0..<count { bytes.storeBytes(of: UInt8.random(in: 0...255, using: &generator), toByteOffset: index, as: UInt8.self) }
    return 0
}
public let kSecRandomDefault: OpaquePointer? = nil
public func SecCopyErrorMessageString(_ status: OSStatus, _ reserved: UnsafeMutableRawPointer?) -> CFString? { nil }
// MODULE: CryptoKit
// CryptoKit stand-in that works: SHA-256 and AES-256-GCM (FIPS 197, SP 800-38D), for tests only.
import CommonCrypto
import Foundation
public protocol Digest: Sequence, Hashable, Sendable, CustomStringConvertible where Element == UInt8 {}
public protocol HashFunction {
    associatedtype Digest: CryptoKit.Digest
    init()
    mutating func update(data: some DataProtocol)
    mutating func update(bufferPointer: UnsafeRawBufferPointer)
    func finalize() -> Digest
    static func hash<D: DataProtocol>(data: D) -> Digest
}
public struct SHA256Digest: Digest {
    let bytes: [UInt8]
    public func makeIterator() -> Array<UInt8>.Iterator { bytes.makeIterator() }
    public var description: String { "SHA256 digest: " + bytes.map { String(format: "%02x", $0) }.joined() }
}
public struct SHA256: HashFunction {
    var core = SHA256Core()
    public init() {}
    public mutating func update(data: some DataProtocol) { Array(data).withUnsafeBytes { core.update($0) } }
    public mutating func update(bufferPointer: UnsafeRawBufferPointer) { core.update(bufferPointer) }
    public func finalize() -> SHA256Digest { SHA256Digest(bytes: core.digest()) }
    public static func hash<D: DataProtocol>(data: D) -> SHA256Digest { var s = SHA256(); s.update(data: data); return s.finalize() }
}
public struct SymmetricKey: Sendable {
    let bytes: [UInt8]
    public init<D: ContiguousBytes>(data: D) { bytes = data.withUnsafeBytes { Array($0) } }
    public init(size: SymmetricKeySize) { bytes = (0..<32).map { _ in UInt8.random(in: 0...255) } }
}
public struct SymmetricKeySize: Sendable { public static let bits256 = SymmetricKeySize() }
public enum CryptoKitError: Error { case authenticationFailure, incorrectKeySize, incorrectParameterSize }
private struct AESCore {
    static let sbox: [UInt8] = {
        var box = [UInt8](repeating: 0, count: 256)
        var p: UInt8 = 1, q: UInt8 = 1
        repeat {
            p = p ^ (p << 1) ^ (p & 0x80 != 0 ? 0x1b : 0)
            q ^= q << 1; q ^= q << 2; q ^= q << 4
            if q & 0x80 != 0 { q ^= 0x09 }
            func r(_ x: UInt8, _ n: UInt8) -> UInt8 { x << n | x >> (8 - n) }
            box[Int(p)] = q ^ r(q, 1) ^ r(q, 2) ^ r(q, 3) ^ r(q, 4) ^ 0x63
        } while p != 1
        box[0] = 0x63
        return box
    }()
    let round: [[UInt8]]
    init(key: [UInt8]) {
        let nk = key.count / 4, rounds = nk + 6
        var w = stride(from: 0, to: key.count, by: 4).map { Array(key[$0..<$0 + 4]) }
        var rcon: UInt8 = 1
        for i in nk..<4 * (rounds + 1) {
            var t = w[i - 1]
            if i % nk == 0 {
                t = [Self.sbox[Int(t[1])] ^ rcon, Self.sbox[Int(t[2])], Self.sbox[Int(t[3])], Self.sbox[Int(t[0])]]
                rcon = rcon << 1 ^ (rcon & 0x80 != 0 ? 0x1b : 0)
            } else if nk > 6, i % nk == 4 { t = t.map { Self.sbox[Int($0)] } }
            w.append(zip(w[i - nk], t).map { $0 ^ $1 })
        }
        round = (0...rounds).map { r in Array(w[4 * r..<4 * r + 4].joined()) }
    }
    func encrypt(_ block: [UInt8]) -> [UInt8] {
        var s = zip(block, round[0]).map { $0 ^ $1 }
        for r in 1..<round.count {
            var t = [UInt8](repeating: 0, count: 16)
            for c in 0..<4 { for row in 0..<4 { t[4 * c + row] = Self.sbox[Int(s[4 * ((c + row) % 4) + row])] } }
            if r < round.count - 1 {
                func x(_ b: UInt8) -> UInt8 { b << 1 ^ (b & 0x80 != 0 ? 0x1b : 0) }
                for c in 0..<4 {
                    let a = Array(t[4 * c..<4 * c + 4]), all = a[0] ^ a[1] ^ a[2] ^ a[3]
                    for row in 0..<4 { t[4 * c + row] = a[row] ^ all ^ x(a[row] ^ a[(row + 1) % 4]) }
                }
            }
            for i in 0..<16 { s[i] = t[i] ^ round[r][i] }
        }
        return s
    }
}
public enum AES {
    public enum GCM {
        public struct Nonce: ContiguousBytes, Sequence, Sendable {
            let bytes: [UInt8]
            public init() { bytes = (0..<12).map { _ in UInt8.random(in: 0...255) } }
            public init<D: DataProtocol>(data: D) throws { guard data.count >= 12 else { throw CryptoKitError.incorrectParameterSize }; bytes = Array(data) }
            public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R { try bytes.withUnsafeBytes(body) }
            public func makeIterator() -> Array<UInt8>.Iterator { bytes.makeIterator() }
        }
        public struct SealedBox: Sendable {
            public let nonce: AES.GCM.Nonce
            public let ciphertext: Data
            public let tag: Data
            public var combined: Data? { nonce.bytes.count == 12 ? Data(nonce.bytes) + ciphertext + tag : nil }
            public init<C: DataProtocol, T: DataProtocol>(nonce: AES.GCM.Nonce, ciphertext: C, tag: T) throws {
                guard tag.count == 16 else { throw CryptoKitError.incorrectParameterSize }
                self.nonce = nonce; self.ciphertext = Data(ciphertext); self.tag = Data(tag)
            }
            public init<D: DataProtocol>(combined: D) throws {
                let all = Array(combined)
                guard all.count >= 28 else { throw CryptoKitError.incorrectParameterSize }
                try self.init(nonce: Nonce(data: Data(all[0..<12])), ciphertext: Data(all[12..<all.count - 16]), tag: Data(all[(all.count - 16)...]))
            }
        }
        private static func run(_ input: [UInt8], key: SymmetricKey, nonce: [UInt8], authenticated: [UInt8], sealing: Bool) -> (output: [UInt8], tag: [UInt8]) {
            let aes = AESCore(key: key.bytes)
            func word(_ b: ArraySlice<UInt8>) -> UInt64 { b.reduce(0) { $0 << 8 | UInt64($1) } }
            let hb = aes.encrypt([UInt8](repeating: 0, count: 16))
            let h = (word(hb[0..<8]), word(hb[8..<16]))
            func multiply(_ x: (UInt64, UInt64)) -> (UInt64, UInt64) {
                var z: (UInt64, UInt64) = (0, 0), v = h
                for i in 0..<128 {
                    if (i < 64 ? x.0 >> UInt64(63 - i) : x.1 >> UInt64(127 - i)) & 1 == 1 { z.0 ^= v.0; z.1 ^= v.1 }
                    let low = v.1 & 1
                    v.1 = v.1 >> 1 | v.0 << 63
                    v.0 = v.0 >> 1 ^ (low == 1 ? 0xe100000000000000 : 0)
                }
                return z
            }
            func hash(_ a: [UInt8], _ c: [UInt8]) -> (UInt64, UInt64) {
                var y: (UInt64, UInt64) = (0, 0)
                for part in [a, c] {
                    var i = 0
                    while i < part.count {
                        var b = Array(part[i..<min(i + 16, part.count)]); b += [UInt8](repeating: 0, count: 16 - b.count)
                        y = multiply((y.0 ^ word(b[0..<8]), y.1 ^ word(b[8..<16]))); i += 16
                    }
                }
                return multiply((y.0 ^ UInt64(a.count) * 8, y.1 ^ UInt64(c.count) * 8))
            }
            func bigEndian(_ value: UInt64, bytes: Int) -> [UInt8] {
                var out: [UInt8] = []
                for index in 0..<bytes { out.append(UInt8(truncatingIfNeeded: value >> UInt64(8 * (bytes - 1 - index)))) }
                return out
            }
            func counter(_ n: UInt32) -> [UInt8] { nonce + bigEndian(UInt64(n), bytes: 4) }
            var output = [UInt8](); output.reserveCapacity(input.count)
            var n: UInt32 = 2, i = 0
            while i < input.count { let pad = aes.encrypt(counter(n)); for j in 0..<min(16, input.count - i) { output.append(input[i + j] ^ pad[j]) }; n += 1; i += 16 }
            let s = hash(authenticated, sealing ? output : input), pad = aes.encrypt(counter(1))
            let sb: [UInt8] = bigEndian(s.0, bytes: 8) + bigEndian(s.1, bytes: 8)
            return (output, zip(sb, pad).map { $0 ^ $1 })
        }
        public static func seal<Plaintext: DataProtocol, AuthenticatedData: DataProtocol>(
            _ message: Plaintext, using key: SymmetricKey, nonce: AES.GCM.Nonce? = nil, authenticating authenticatedData: AuthenticatedData
        ) throws -> AES.GCM.SealedBox {
            let nonce = nonce ?? Nonce()
            let r = run(Array(message), key: key, nonce: nonce.bytes, authenticated: Array(authenticatedData), sealing: true)
            return try SealedBox(nonce: nonce, ciphertext: Data(r.output), tag: Data(r.tag))
        }
        public static func seal<Plaintext: DataProtocol>(_ message: Plaintext, using key: SymmetricKey, nonce: AES.GCM.Nonce? = nil) throws -> AES.GCM.SealedBox {
            try seal(message, using: key, nonce: nonce, authenticating: Data())
        }
        public static func open<AuthenticatedData: DataProtocol>(
            _ sealedBox: AES.GCM.SealedBox, using key: SymmetricKey, authenticating authenticatedData: AuthenticatedData
        ) throws -> Data {
            let r = run(Array(sealedBox.ciphertext), key: key, nonce: sealedBox.nonce.bytes, authenticated: Array(authenticatedData), sealing: false)
            guard Data(r.tag) == sealedBox.tag else { throw CryptoKitError.authenticationFailure }
            return Data(r.output)
        }
        public static func open(_ sealedBox: AES.GCM.SealedBox, using key: SymmetricKey) throws -> Data { try open(sealedBox, using: key, authenticating: Data()) }
    }
}
// MODULE: CommonCrypto
// CommonCrypto stand-in that works: SHA-256 and PBKDF2 with HMAC-SHA-256 (also what the CryptoKit stand-in is made of).
public struct SHA256Core: Sendable {
    static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
        0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
        0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]
    public private(set) var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
    private var pending: [UInt8] = []
    private var length: UInt64 = 0
    public init() {}
    public mutating func update(_ bytes: UnsafeRawBufferPointer) {
        length += UInt64(bytes.count)
        var index = 0
        if !pending.isEmpty {
            while index < bytes.count, pending.count < 64 { pending.append(bytes[index]); index += 1 }
            if pending.count == 64 {
                let block = pending
                block.withUnsafeBytes { compress($0, at: 0) }
                pending.removeAll(keepingCapacity: true)
            }
        }
        while index + 64 <= bytes.count { compress(bytes, at: index); index += 64 }
        while index < bytes.count { pending.append(bytes[index]); index += 1 }
    }
    private mutating func compress(_ p: UnsafeRawBufferPointer, at offset: Int) {
        withUnsafeTemporaryAllocation(of: UInt32.self, capacity: 64) { w in
            for i in 0..<16 {
                let j = offset + i * 4
                w[i] = UInt32(p[j]) << 24 | UInt32(p[j + 1]) << 16 | UInt32(p[j + 2]) << 8 | UInt32(p[j + 3])
            }
            func r(_ x: UInt32, _ n: UInt32) -> UInt32 { x >> n | x << (32 &- n) }
            for i in 16..<64 {
                let a = w[i - 15], b = w[i - 2]
                let s0: UInt32 = r(a, 7) ^ r(a, 18) ^ (a >> 3)
                let s1: UInt32 = r(b, 17) ^ r(b, 19) ^ (b >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }
            var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7]
            Self.k.withUnsafeBufferPointer { k in
                for i in 0..<64 {
                    let s1: UInt32 = r(e, 6) ^ r(e, 11) ^ r(e, 25)
                    let ch: UInt32 = (e & f) ^ (~e & g)
                    let t1: UInt32 = hh &+ s1 &+ ch &+ k[i] &+ w[i]
                    let s0: UInt32 = r(a, 2) ^ r(a, 13) ^ r(a, 22)
                    let maj: UInt32 = (a & b) ^ (a & c) ^ (b & c)
                    let t2: UInt32 = s0 &+ maj
                    hh = g; g = f; f = e; e = d &+ t1; d = c; c = b; b = a; a = t1 &+ t2
                }
            }
            h[0] = h[0] &+ a; h[1] = h[1] &+ b; h[2] = h[2] &+ c; h[3] = h[3] &+ d
            h[4] = h[4] &+ e; h[5] = h[5] &+ f; h[6] = h[6] &+ g; h[7] = h[7] &+ hh
        }
    }
    public func digest() -> [UInt8] {
        var copy = self
        let bits = length * 8
        var tail: [UInt8] = [0x80]
        while (copy.pending.count + tail.count) % 64 != 56 { tail.append(0) }
        for shift in stride(from: 56, through: 0, by: -8) { tail.append(UInt8(truncatingIfNeeded: bits >> UInt64(shift))) }
        tail.withUnsafeBytes { copy.update($0) }
        return copy.h.flatMap { [UInt8(truncatingIfNeeded: $0 >> 24), UInt8(truncatingIfNeeded: $0 >> 16), UInt8(truncatingIfNeeded: $0 >> 8), UInt8(truncatingIfNeeded: $0)] }
    }
    public static func hash(_ bytes: [UInt8]) -> [UInt8] { var s = SHA256Core(); bytes.withUnsafeBytes { s.update($0) }; return s.digest() }
}
public struct HMAC256Core: Sendable {
    let inner: SHA256Core, outer: SHA256Core
    public init(key: [UInt8]) {
        var block = key.count > 64 ? SHA256Core.hash(key) : key
        block += [UInt8](repeating: 0, count: 64 - block.count)
        var i = SHA256Core(), o = SHA256Core()
        block.map { $0 ^ 0x36 }.withUnsafeBytes { i.update($0) }
        block.map { $0 ^ 0x5c }.withUnsafeBytes { o.update($0) }
        inner = i; outer = o
    }
    public func code(_ message: [UInt8]) -> [UInt8] {
        var i = inner, o = outer
        message.withUnsafeBytes { i.update($0) }
        i.digest().withUnsafeBytes { o.update($0) }
        return o.digest()
    }
}
public typealias CC_LONG = UInt32
public let CC_SHA256_DIGEST_LENGTH: Int32 = 32
@discardableResult
public func CC_SHA256(_ data: UnsafeRawPointer?, _ len: CC_LONG, _ md: UnsafeMutablePointer<UInt8>?) -> UnsafeMutablePointer<UInt8>? {
    var s = SHA256Core()
    s.update(UnsafeRawBufferPointer(start: data, count: Int(len)))
    for (index, byte) in s.digest().enumerated() { md?[index] = byte }
    return md
}
// PBKDF2 (CommonKeyDerivation.h; Storage's export key). The C enums' constants import as Int, the typedefs as UInt32.
public typealias CCPBKDFAlgorithm = UInt32
public typealias CCPseudoRandomAlgorithm = UInt32
public var kCCPBKDF2: Int { 2 }
public var kCCPRFHmacAlgSHA256: Int { 3 }
public var kCCSuccess: Int { 0 }
// The SDK's `password` is a `const char *`; Swift lets a `[UInt8]` through to an imported C function (SE-0324), and a function
// declared in Swift does not, so both pointee types are declared.
public func CCKeyDerivationPBKDF(
    _ algorithm: CCPBKDFAlgorithm, _ password: UnsafePointer<CChar>!, _ passwordLen: Int, _ salt: UnsafePointer<UInt8>!, _ saltLen: Int,
    _ prf: CCPseudoRandomAlgorithm, _ rounds: UInt32, _ derivedKey: UnsafeMutablePointer<UInt8>!, _ derivedKeyLen: Int
) -> Int32 {
    password.withMemoryRebound(to: UInt8.self, capacity: passwordLen) { CCKeyDerivationPBKDF(algorithm, $0, passwordLen, salt, saltLen, prf, rounds, derivedKey, derivedKeyLen) }
}
public func CCKeyDerivationPBKDF(
    _ algorithm: CCPBKDFAlgorithm, _ password: UnsafePointer<UInt8>!, _ passwordLen: Int, _ salt: UnsafePointer<UInt8>!, _ saltLen: Int,
    _ prf: CCPseudoRandomAlgorithm, _ rounds: UInt32, _ derivedKey: UnsafeMutablePointer<UInt8>!, _ derivedKeyLen: Int
) -> Int32 {
    let mac = HMAC256Core(key: Array(UnsafeBufferPointer(start: password, count: passwordLen)))
    let saltBytes = Array(UnsafeBufferPointer(start: salt, count: saltLen))
    var written = 0
    var block: UInt32 = 1
    while written < derivedKeyLen {
        var u = mac.code(saltBytes + [UInt8(truncatingIfNeeded: block >> 24), UInt8(truncatingIfNeeded: block >> 16), UInt8(truncatingIfNeeded: block >> 8), UInt8(truncatingIfNeeded: block)])
        var t = u
        for _ in 1..<max(rounds, 1) { u = mac.code(u); for i in 0..<32 { t[i] ^= u[i] } }
        for byte in t where written < derivedKeyLen { derivedKey[written] = byte; written += 1 }
        block += 1
    }
    return 0
}
// MODULE: AuthenticationServices
import Foundation
import UIKit
public typealias ASPresentationAnchor = UIWindow
public enum ASWebAuthenticationSessionError: Error {
    public enum Code: Int, Sendable { case canceledLogin = 1, presentationContextNotProvided = 2, presentationContextInvalid = 3 }
}
public let ASWebAuthenticationSessionErrorDomain: String = "com.apple.AuthenticationServices.WebAuthenticationSession"
public protocol ASWebAuthenticationPresentationContextProviding: NSObjectProtocol {
    @MainActor func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor
}
open class ASWebAuthenticationSession: NSObject, @unchecked Sendable {
    public typealias CompletionHandler = (URL?, (any Error)?) -> Void
    public init(url URL: URL, callbackURLScheme: String?, completionHandler: @escaping CompletionHandler) {}
    public struct Callback: Sendable {
        public static func customScheme(_ s: String) -> Callback { Callback() }
    }
    public init(url URL: URL, callback: Callback, completionHandler: @escaping CompletionHandler) {}
    weak open var presentationContextProvider: (any ASWebAuthenticationPresentationContextProviding)?
    open var prefersEphemeralWebBrowserSession: Bool = false
    open func start() -> Bool { false }
    open func cancel() {}
    open var canStart: Bool { true }
}

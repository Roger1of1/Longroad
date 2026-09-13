import CryptoKit
import Foundation
import SwiftData

/// 加密导出。
///
/// 存储文件设了 `isExcludedFromBackup`，所以这是唯一的备份与换机路径。
/// 用 AES-GCM：它同时提供机密性与完整性，密文被改会解密失败而不是静默返回垃圾。
public enum VitalsExport {
    /// 文件格式版本。
    public static let formatVersion: UInt8 = 1
    private static let saltLength = 32
    private static let nonceLength = 12
    /// HKDF 的 info 串，绑定用途。
    private static let info = Data("dualvitals-export-v1".utf8)

    /// 布局：[1 字节版本][32 字节盐][12 字节 nonce][密文 + 16 字节 tag]
    public static func encrypt(_ envelope: ExportEnvelope, passphrase: String) throws -> Data {
        let plaintext = try JSONEncoder().encode(envelope)
        var salt = Data(count: saltLength)
        let status = salt.withUnsafeMutableBytes { buffer -> Int32 in
            guard let base = buffer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, saltLength, base)
        }
        guard status == errSecSuccess else { throw ExportError.corrupted }

        let key = derivedKey(passphrase: passphrase, salt: salt)
        let nonce = try AES.GCM.Nonce(data: randomBytes(nonceLength))
        let sealed = try AES.GCM.seal(plaintext, using: key, nonce: nonce)

        var output = Data([formatVersion])
        output.append(salt)
        output.append(Data(nonce))
        output.append(sealed.ciphertext)
        output.append(sealed.tag)
        return output
    }

    public static func decrypt(_ data: Data, passphrase: String) throws -> ExportEnvelope {
        let headerLength = 1 + saltLength + nonceLength
        // 至少要有头部加 16 字节 tag。
        guard data.count > headerLength + 16 else { throw ExportError.corrupted }
        guard data[data.startIndex] == formatVersion else {
            throw ExportError.unsupportedVersion(Int(data[data.startIndex]))
        }

        let saltRange = data.index(data.startIndex, offsetBy: 1)..<data.index(data.startIndex, offsetBy: 1 + saltLength)
        let nonceRange = saltRange.upperBound..<data.index(saltRange.upperBound, offsetBy: nonceLength)
        let bodyRange = nonceRange.upperBound..<data.endIndex
        let tagStart = data.index(data.endIndex, offsetBy: -16)

        let salt = Data(data[saltRange])
        let key = derivedKey(passphrase: passphrase, salt: salt)

        do {
            let box = try AES.GCM.SealedBox(
                nonce: AES.GCM.Nonce(data: data[nonceRange]),
                ciphertext: data[bodyRange.lowerBound..<tagStart],
                tag: data[tagStart...]
            )
            let plaintext = try AES.GCM.open(box, using: key)
            return try JSONDecoder().decode(ExportEnvelope.self, from: plaintext)
        } catch is DecodingError {
            throw ExportError.corrupted
        } catch {
            // AES-GCM 无法区分"密码错"与"被篡改"，两者都归为 wrongPassphrase。
            throw ExportError.wrongPassphrase
        }
    }

    private static func derivedKey(passphrase: String, salt: Data) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(
            inputKeyMaterial: SymmetricKey(data: Data(passphrase.utf8)),
            salt: salt, info: info, outputByteCount: 32
        )
    }

    private static func randomBytes(_ count: Int) throws -> Data {
        var bytes = Data(count: count)
        let status = bytes.withUnsafeMutableBytes { buffer -> Int32 in
            guard let base = buffer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, count, base)
        }
        guard status == errSecSuccess else { throw ExportError.corrupted }
        return bytes
    }
}

extension VitalsStore {
    /// 把全库导成可加密的载荷。
    public func exportEnvelope() throws -> ExportEnvelope {
        let observations = try modelContext.fetch(
            FetchDescriptor<RawObservation>(sortBy: [SortDescriptor(\.observedAt)])
        ).map {
            ExportEnvelope.Observation(
                kind: $0.kind, externalID: $0.externalID, payload: $0.payload,
                observedAt: $0.observedAt, sourceUpdatedAt: $0.sourceUpdatedAt
            )
        }
        let settlements = try modelContext.fetch(
            FetchDescriptor<DailySettlement>(sortBy: [SortDescriptor(\.settledAt)])
        ).map {
            ExportEnvelope.Settlement(
                cycleID: $0.cycleID, settledAt: $0.settledAt,
                microlives: $0.microlives, dataQuality: $0.dataQuality,
                isProvisional: $0.isProvisional
            )
        }
        let events = try modelContext.fetch(
            FetchDescriptor<EventLogEntry>(sortBy: [SortDescriptor(\.recordedAt)])
        ).map {
            ExportEnvelope.Event(
                recordedAt: $0.recordedAt, cycleID: $0.cycleID,
                kind: $0.kind, detail: $0.detail
            )
        }
        return ExportEnvelope(
            schemaVersion: 1, engineVersion: VitalsSchema.engineVersion,
            exportedAt: Date(),
            observations: observations, settlements: settlements, events: events
        )
    }
}

import Foundation
import CryptoKit

/// 与 kgapi 网关约定的 ECDH + AES-256-GCM 信封。
/// 仓库里只有服务端公钥；客户端每次请求临时生成 P-256 密钥，私钥不落盘、不出网。
enum Gateway {
    static let base = "https://kgapi.cunc.top"
    static let path = "/v1/gw"

    private static let serverPublicKeyB64 = "BNPePaSaYAQ+yTx84CBcUP9kgjykOOX1wiyoUA5070TTF4ICoYKoSZik1eKrAuw27KYQL8AoYARBhxPSBY4vGWI="

    private static let serverKey: P256.KeyAgreement.PublicKey? = {
        guard let data = Data(base64Encoded: serverPublicKeyB64) else { return nil }
        return try? P256.KeyAgreement.PublicKey(x963Representation: data)
    }()

    struct Envelope: Codable {
        let v: Int
        let id: String
        let ts: Int64
        let pub: String?
        let nonce: String
        let data: String
        let tag: String
    }

    struct Sealed {
        let env: Envelope
        let respKey: SymmetricKey
    }

    enum GatewayError: Error {
        case badEnvelope
        case noServerKey
    }

    static func seal(_ plain: [String: Any]) throws -> Sealed {
        guard let serverKey = serverKey else { throw GatewayError.noServerKey }
        let priv = P256.KeyAgreement.PrivateKey()
        let pub = priv.publicKey.x963Representation.base64EncodedString()
        let shared = try priv.sharedSecretFromKeyAgreement(with: serverKey)
        let reqKey = shared.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(),
                                                    sharedInfo: Data("kgapi-req-v2".utf8),
                                                    outputByteCount: 32)
        let respKey = shared.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(),
                                                     sharedInfo: Data("kgapi-resp-v2".utf8),
                                                     outputByteCount: 32)
        let id = UUID().uuidString
        let ts = Int64(Date().timeIntervalSince1970 * 1000)
        let body = try JSONSerialization.data(withJSONObject: plain, options: [])
        let nonceBytes = Data((0..<12).map { _ in UInt8.random(in: 0...255) })
        let nonce = try AES.GCM.Nonce(data: nonceBytes)
        let box = try AES.GCM.seal(body, using: reqKey, nonce: nonce,
                                   authenticating: aadReq(id: id, ts: ts, pub: pub))
        let env = Envelope(v: 2, id: id, ts: ts, pub: pub,
                           nonce: nonceBytes.base64EncodedString(),
                           data: box.ciphertext.base64EncodedString(),
                           tag: box.tag.base64EncodedString())
        return Sealed(env: env, respKey: respKey)
    }

    static func open(_ env: Envelope, respKey: SymmetricKey) throws -> Data {
        guard env.v == 2,
              let nonceData = Data(base64Encoded: env.nonce),
              let cipher = Data(base64Encoded: env.data),
              let tag = Data(base64Encoded: env.tag),
              nonceData.count == 12, tag.count == 16 else {
            throw GatewayError.badEnvelope
        }
        let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: nonceData), ciphertext: cipher, tag: tag)
        return try AES.GCM.open(box, using: respKey, authenticating: aadResp(id: env.id, ts: env.ts))
    }

    private static func aadReq(id: String, ts: Int64, pub: String) -> Data {
        Data("2|\(id)|\(ts)|\(pub)".utf8)
    }

    private static func aadResp(id: String, ts: Int64) -> Data {
        Data("2|\(id)|\(ts)".utf8)
    }
}

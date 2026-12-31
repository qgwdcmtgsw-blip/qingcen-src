import Foundation
import CryptoKit

/// 接口响应缓存：内存 + Caches 目录。
/// 目的：
/// 1. 10 分钟内重复打开 App 直接读缓存，不再把所有列表重新请求一遍；
/// 2. 断网或请求失败时回退到上一次成功结果，主界面不会只剩空白；
/// 3. 只缓存成功响应，登录/验证码这类接口不落盘。
final class ResponseCache {
    static let shared = ResponseCache()

    /// 冷启动/切页时直接拿来用的新鲜期；过期后仍会先显示旧数据再刷新
    static let freshAge: TimeInterval = 600

    private let dir: URL
    private let lock = NSLock()
    private var memory: [String: (Date, [String: Any])] = [:]

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        dir = base.appendingPathComponent("api-cache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    func key(path: String, params: [String: String], guest: Bool, identity: String = "") -> String {
        let query = params.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "&")
        let raw = "\(guest ? "guest" : "user:\(identity)")|\(path)|\(query)"
        return SHA256.hash(data: Data(raw.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    /// maxAge 传 nil 表示不限制新鲜度（断网兜底用）
    func load(_ key: String, maxAge: TimeInterval? = nil) -> [String: Any]? {
        lock.lock()
        if let hit = memory[key] {
            let fresh = maxAge.map { Date().timeIntervalSince(hit.0) <= $0 } ?? true
            lock.unlock()
            return fresh ? hit.1 : nil
        }
        lock.unlock()

        let url = dir.appendingPathComponent(key).appendingPathExtension("json")
        guard let data = try? Data(contentsOf: url),
              let raw = try? JSONSerialization.jsonObject(with: data),
              let box = raw as? [String: Any],
              let stamp = box["t"] as? Double,
              let obj = box["o"] as? [String: Any] else {
            return nil
        }
        let date = Date(timeIntervalSince1970: stamp)
        lock.lock()
        memory[key] = (date, obj)
        lock.unlock()
        if let maxAge = maxAge, Date().timeIntervalSince(date) > maxAge { return nil }
        return obj
    }

    func save(_ obj: [String: Any], key: String) {
        // 上游明确返回失败时不覆盖上一次成功结果
        if let status = obj["status"] as? Int, status <= 0 { return }
        guard JSONSerialization.isValidJSONObject(obj) else { return }

        lock.lock()
        memory[key] = (Date(), obj)
        lock.unlock()

        let box: [String: Any] = ["t": Date().timeIntervalSince1970, "o": obj]
        guard let data = try? JSONSerialization.data(withJSONObject: box) else { return }
        let url = dir.appendingPathComponent(key).appendingPathExtension("json")
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func clear() {
        lock.lock()
        memory.removeAll()
        lock.unlock()
        let files = (try? FileManager.default.contentsOfDirectory(at: dir,
                                                                  includingPropertiesForKeys: nil)) ?? []
        for f in files { try? FileManager.default.removeItem(at: f) }
    }
}

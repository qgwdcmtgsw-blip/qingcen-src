import Foundation
import UIKit

/// 客户端存活上报：App 启动、回到前台、以及每 5 分钟给网关发一次心跳，
/// 后台「在线设备」页据此显示在线数、App 版本、iOS 版本、机型、IP 与地区。
/// 只带设备标识（本机随机生成）和版本信息，不上报任何账号内容。
enum Presence {
    private static let idKey = "qc.device.id"
    private static let lastKey = "qc.device.lastPing"

    /// 本机随机 id，重装才会变
    static var deviceId: String {
        if let s = UserDefaults.standard.string(forKey: idKey), !s.isEmpty { return s }
        let s = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        UserDefaults.standard.set(s, forKey: idKey)
        return s
    }

    private static var timer: Timer?
    private static var observer: NSObjectProtocol?

    static func start() {
        send()
        timer?.invalidate()
        let t = Timer(timeInterval: 300, repeats: true) { _ in send() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        if observer == nil {
            observer = NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { _ in
                // 从后台回来时如果离上次心跳超过 1 分钟就补一次
                let last = UserDefaults.standard.double(forKey: lastKey)
                if Date().timeIntervalSince1970 - last > 60 { send() }
            }
        }
    }

    /// 发一次心跳；失败静默，下次再试
    static func send() {
        let raw = Store.shared.baseUrl.trimmingCharacters(in: .whitespaces)
        let root = raw.isEmpty ? Gateway.base : raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: root + "/v1/alive") else { return }

        let info = Bundle.main.infoDictionary
        let ver = info?["CFBundleShortVersionString"] as? String ?? "0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        let body: [String: String] = [
            "id": deviceId,
            "ver": ver,
            "build": build,
            "os": UIDevice.current.systemVersion,
            "model": deviceModel(),
            "locale": Locale.current.identifier,
            "tz": TimeZone.current.identifier
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return }

        var req = URLRequest(url: url, timeoutInterval: 10)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Qcmusic/" + ver, forHTTPHeaderField: "User-Agent")
        req.setValue(Store.guestKey, forHTTPHeaderField: "X-Guest-Key")
        req.httpBody = data
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastKey)
        URLSession.shared.dataTask(with: req) { _, _, _ in }.resume()
    }

    /// 机型标识，例如 iPhone15,2
    private static func deviceModel() -> String {
        var info = utsname()
        uname(&info)
        let mirror = Mirror(reflecting: info.machine)
        return mirror.children.reduce("") { id, element in
            guard let value = element.value as? Int8, value != 0 else { return id }
            return id + String(UnicodeScalar(UInt8(value)))
        }
    }
}

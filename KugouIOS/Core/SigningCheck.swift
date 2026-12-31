import Foundation
import CoreFoundation

/// 读签名里的 application-identifier 用的系统符号
@_silgen_name("SecTaskCreateFromSelf")
private func KGSecTaskCreateFromSelf(_ allocator: CFAllocator?) -> CFTypeRef?

@_silgen_name("SecTaskCopyValueForEntitlement")
private func KGSecTaskCopyValueForEntitlement(_ task: CFTypeRef?,
                                              _ key: CFString,
                                              _ error: UnsafeMutablePointer<Unmanaged<CFError>?>?)
    -> Unmanaged<CFTypeRef>?

// MARK: - 签名自检

/// iOS 的 MediaRemote 是按签名里的 application-identifier（App ID）去拉起
/// 「正在播放」的那个 App 的，不是按 Bundle ID 找。
/// 用第三方签名工具重签时，如果 Bundle ID 和描述文件里的 App ID 不一致，
/// App 能正常装、能播歌、URL scheme 也能唤起，只有锁屏 / 控制中心点
/// 「正在播放」卡片唤不回 App（有时会跳 App Store）。
/// 这里把两个值读出来比一下，不一致就在启动时提示怎么重签。
enum SigningCheck {

    /// 自定义 scheme 与 Bundle ID 一致时返回 nil；不一致返回给用户看的文案
    static func bundleIDMismatchHint() -> String? {
        guard let task = KGSecTaskCreateFromSelf(nil),
              let unmanaged = KGSecTaskCopyValueForEntitlement(task, "application-identifier" as CFString, nil)
        else { return nil }
        guard let value = unmanaged.takeRetainedValue() as? String else { return nil }

        // 形如 TEAMID.com.foo.bar，去掉 Team 前缀就是描述文件里的 App ID
        guard let dot = value.firstIndex(of: ".") else { return nil }
        let appID = String(value[value.index(after: dot)...])
        guard let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty else { return nil }
        // 通配符描述文件签名时，系统会把 App ID 展开成 Bundle ID，这里自然相等
        guard bundleID != appID else { return nil }

        return """
        签名用的 App ID 是 \(appID)，当前 Bundle ID 是 \(bundleID)。

        两者不一致时，锁屏 / 控制中心点「正在播放」唤不回 App（点 URL scheme 反而正常）。
        重签时把签名工具里的 Bundle ID 改成 \(appID)，或者换一份通配符（*）描述文件即可。
        """
    }
}

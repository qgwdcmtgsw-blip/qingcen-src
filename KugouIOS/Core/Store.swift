import Foundation

/// 本地状态：接口地址、登录态、收藏、听歌偏好。都落 UserDefaults。
final class Store: ObservableObject {
    static let shared = Store()

    private let d = UserDefaults.standard

    @Published var baseUrl: String {
        didSet { d.set(baseUrl, forKey: "baseUrl") }
    }
    @Published var cookie: String {
        didSet { d.set(cookie, forKey: "cookie") }
    }
    @Published var userId: String {
        didSet { d.set(userId, forKey: "userId") }
    }
    @Published var nickname: String {
        didSet { d.set(nickname, forKey: "nickname") }
    }
    @Published var avatar: String {
        didSet { d.set(avatar, forKey: "avatar") }
    }
    @Published var quality: String {
        didSet { d.set(quality, forKey: "quality") }
    }

    /// 外观：auto / light / dark
    @Published var theme: String {
        didSet { d.set(theme, forKey: "theme") }
    }
    /// 播放页风格：classic（原版）/ primuse（Primuse 式）
    @Published var playerStyle: String {
        didSet { d.set(playerStyle, forKey: "playerStyle") }
    }
    /// 播放倍速，0.5 ~ 2.0，1 为原速
    @Published var playbackSpeed: Double {
        didSet { d.set(playbackSpeed, forKey: "playbackSpeed") }
    }
    @Published var favHashes: [String] {
        didSet { d.set(favHashes, forKey: "favHashes") }
    }
    /// 本机收藏的歌单（区别于歌曲收藏 favHashes）
    @Published var favPlaylists: [FavPl] {
        didSet { d.set(Store.encodeFavPl(favPlaylists), forKey: "favPlaylists") }
    }
    @Published var searchHistory: [String] {
        didSet { d.set(searchHistory, forKey: "searchHistory") }
    }
    /// 风格推荐选中的标签（形如 S14,L3,M5），空字符串表示用接口默认
    @Published var styleTags: String {
        didSet { d.set(styleTags, forKey: "styleTags") }
    }

    @Published var recent: [Song] {
        didSet { d.set(Store.encodeSongs(recent), forKey: "recentSongs") }
    }

    /// 已下载的歌（本地音乐），文件在沙盒 Documents/Downloads
    @Published var downloads: [Song] {
        didSet { d.set(Store.encodeSongs(downloads), forKey: "downloadSongs") }
    }

    var loggedIn: Bool { !cookie.isEmpty && !userId.isEmpty }

    /// 加密网关：访客和登录请求都走这里，服务端解密后再转发给上游
    static let gatewayBase = "https://kgapi.cunc.top"
    /// 兼容旧代码里的名字
    static let guestBase = gatewayBase
    /// 访客代理的访问钥匙（只挡爬虫，真正的账号 Cookie 在服务端）
    static let guestKey = "qg_ab483edb62f0d0cc"

    private init() {
        // 老版本存的是上游地址 kgg.cunc.top，升级后统一改成加密网关
        let savedBase = d.string(forKey: "baseUrl") ?? ""
        baseUrl = savedBase.contains("kgapi.cunc.top") ? savedBase : Store.gatewayBase
        cookie = d.string(forKey: "cookie") ?? ""
        userId = d.string(forKey: "userId") ?? ""
        nickname = d.string(forKey: "nickname") ?? ""
        avatar = d.string(forKey: "avatar") ?? ""
        quality = d.string(forKey: "quality") ?? "auto"
        theme = d.string(forKey: "theme") ?? "auto"
        playerStyle = d.string(forKey: "playerStyle") ?? "classic"
        let sp = d.double(forKey: "playbackSpeed")
        playbackSpeed = (sp >= 0.5 && sp <= 2.0) ? sp : 1.0
        favHashes = d.stringArray(forKey: "favHashes") ?? []
        favPlaylists = Store.decodeFavPl(d.string(forKey: "favPlaylists") ?? "")
        searchHistory = d.stringArray(forKey: "searchHistory") ?? []
        styleTags = d.string(forKey: "styleTags") ?? ""
        recent = Store.decodeSongs(d.string(forKey: "recentSongs") ?? "")
        // 沙盒路径每次安装都会变，启动时按 hash 重新算；文件不在了就当没下过
        downloads = Store.decodeSongs(d.string(forKey: "downloadSongs") ?? "").compactMap { s -> Song? in
            guard FileManager.default.fileExists(atPath: DL.path(hash: s.hash)) else { return nil }
            return Store.normalized(s)
        }
    }

    /// 已下载的歌：把播放路径和封面换成沙盒里的本地副本（离线可用）
    static func normalized(_ s: Song) -> Song {
        guard FileManager.default.fileExists(atPath: DL.path(hash: s.hash)) else { return s }
        var x = s
        x.localFile = DL.path(hash: s.hash)
        if let c = DL.localCover(s.hash) { x.cover = c }
        return x
    }

    private static func encodeSongs(_ list: [Song]) -> String {
        guard let data = try? JSONEncoder().encode(list) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static func decodeSongs(_ s: String) -> [Song] {
        guard let data = s.data(using: .utf8),
              let list = try? JSONDecoder().decode([Song].self, from: data) else { return [] }
        return list
    }

    /// 播放时记一笔，最多留 50 首
    func addRecent(_ s: Song) {
        let item = Store.normalized(s)
        var list = recent.filter { $0.hash != item.hash }
        list.insert(item, at: 0)
        recent = Array(list.prefix(50))
    }

    func clearRecent() { recent = [] }

    func addDownload(_ s: Song) {
        var list = downloads.filter { $0.hash != s.hash }
        list.insert(Store.normalized(s), at: 0)
        downloads = list
    }

    func removeDownload(_ hash: String) {
        try? FileManager.default.removeItem(atPath: DL.path(hash: hash))
        try? FileManager.default.removeItem(atPath: DL.coverPath(hash: hash))
        try? FileManager.default.removeItem(atPath: DL.lyricPath(hash: hash))
        downloads = downloads.filter { $0.hash != hash }
    }

    func isFav(_ hash: String) -> Bool { favHashes.contains(hash) }

    func toggleFav(_ hash: String) {
        if let i = favHashes.firstIndex(of: hash) {
            favHashes.remove(at: i)
        } else {
            favHashes.append(hash)
        }
    }

    func isFavPlaylist(_ id: String) -> Bool { favPlaylists.contains { $0.id == id } }

    func toggleFavPlaylist(_ id: String, name: String, cover: String) {
        if let i = favPlaylists.firstIndex(where: { $0.id == id }) {
            favPlaylists.remove(at: i)
        } else {
            favPlaylists.insert(FavPl(id: id, name: name, cover: cover), at: 0)
        }
    }

    private static func encodeFavPl(_ list: [FavPl]) -> String {
        guard let data = try? JSONEncoder().encode(list) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static func decodeFavPl(_ s: String) -> [FavPl] {
        guard let data = s.data(using: .utf8),
              let list = try? JSONDecoder().decode([FavPl].self, from: data) else { return [] }
        return list
    }

    func logout() {
        cookie = ""
        userId = ""
        nickname = ""
        avatar = ""
        ResponseCache.shared.clear()
    }

    func pushHistory(_ kw: String) {
        let q = kw.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        var list = searchHistory.filter { $0 != q }
        list.insert(q, at: 0)
        searchHistory = Array(list.prefix(12))
    }

    func clearHistory() { searchHistory = [] }
}

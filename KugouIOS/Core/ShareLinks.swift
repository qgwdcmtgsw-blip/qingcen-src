import Foundation

/// 分享：把整首歌的信息打包成一段密文 token（网关加密），
/// 分享链接里只有 token，不带 hash / 歌名 / 歌手 / 封面。
enum SharePack {
    static let apiBase = "https://kgapi.cunc.top"
    static let pageBase = "https://dl.cunc.top/share/song.html"

    /// App 打包 → 分享页链接
    static func makeLink(for s: Song, _ done: @escaping (URL?) -> Void) {
        guard let u = URL(string: apiBase + "/share/pack") else { return done(nil) }
        var r = URLRequest(url: u)
        r.httpMethod = "POST"
        r.timeoutInterval = 15
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "hash": s.hash,
            "name": s.name,
            "singer": s.singer,
            "album": s.album,
            "cover": s.cover.hasPrefix("http") ? s.cover : "",
            "duration": s.duration,
            "albumId": s.albumId,
            "albumAudioId": s.albumAudioId,
        ]
        r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        URLSession.shared.dataTask(with: r) { data, _, _ in
            var link: URL?
            if let data = data,
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let t = obj["t"] as? String, !t.isEmpty {
                link = URL(string: pageBase + "?t=" + t)
            }
            DispatchQueue.main.async { done(link) }
        }.resume()
    }

    /// 深链里的 token → 歌（带上 albumAudioId，评论 / 歌曲相关都能用）
    static func resolve(token: String, _ done: @escaping (Song?) -> Void) {
        guard let u = URL(string: apiBase + "/share/song?t=" + token) else { return done(nil) }
        var r = URLRequest(url: u)
        r.timeoutInterval = 15
        URLSession.shared.dataTask(with: r) { data, _, _ in
            var song: Song?
            if let data = data,
               let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let hash = o["hash"] as? String, !hash.isEmpty {
                song = Song(hash: hash,
                            name: (o["name"] as? String) ?? "",
                            singer: (o["singer"] as? String) ?? "",
                            album: (o["album"] as? String) ?? "",
                            duration: (o["duration"] as? Int) ?? 0,
                            cover: (o["cover"] as? String) ?? "",
                            albumAudioId: (o["albumAudioId"] as? String) ?? "",
                            albumId: (o["albumId"] as? String) ?? "")
            }
            DispatchQueue.main.async { done(song) }
        }.resume()
    }
}

/// 分享面板要用的包装（sheet(item:) 需要 Identifiable）
struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

import Foundation

// MARK: - 数据模型

struct Song: Identifiable, Equatable, Codable {
    var hash: String
    var name: String
    var singer: String
    var album: String
    var duration: Int
    var cover: String
    var albumAudioId: String
    /// 歌词搜索关联用的 mixsongid（ID/MixSongID），与评论/排行用的 albumAudioId 区分
    var mixSongId: String? = nil
    var albumId: String
    /// 已下载时指向沙盒里的本地文件，边下边播/离线播放用
    var localFile: String? = nil
    /// 榜单行上的音质小标（无损 / HQ），没有就不显示
    var quality: String? = nil
    /// 有 MV 时显示小标
    var hasMV: Bool? = nil
    /// 榜单行上的动态小标，如「新上榜」
    var chartTag: String? = nil
    var id: String { hash }
}

/// 风格推荐里的一个可选标签（S14 华语流行 / L3 日语 / M5 放松 / C8 跑步&骑行…）
struct StyleTag: Identifiable, Hashable {
    var id: String
    var name: String
}

/// 标签分组：风格 / 语种 / 心情 / 场景
struct StyleTagGroup: Identifiable, Hashable {
    var id: String
    var name: String
    var tags: [StyleTag]
}

/// 免费听场景（热门 / 专注 / 运动 / 睡前…），红心Radio、小众Radio 的 tagid 是负值
struct AiScene: Identifiable, Hashable {
    var id: String
    var name: String
    var tagid: Int
    var icon: String
}

/// 新歌速递地区分组
enum NewSongArea: String, CaseIterable, Identifiable {
    case chinese, eu, korea, japan, all
    var id: String { rawValue }
    var title: String {
        switch self {
        case .chinese: return "华语"
        case .eu: return "欧美"
        case .korea: return "韩国"
        case .japan: return "日本"
        case .all: return "全部"
        }
    }
    /// 首页卡片顺序：华语在前，欧美紧随其后
    static var homeOrder: [NewSongArea] { [.chinese, .eu, .korea, .japan, .all] }
}

struct Tile: Identifiable {
    var id: String
    var name: String
    var cover: String
    var sub: String
    var kind: Int // 1 歌单, 2 榜单, 3 歌手
    var extra: String = ""
    /// 榜单分组（classify 1..5），非榜单为空
    var group: String = ""
    /// 歌单播放量（歌单广场卡片左下角那个数字）
    var playCount: Int = 0
}

/// 榜单卡片里的前三首（/rank/list?withsong=1 → songinfo）
struct RankSongPreview: Identifiable, Hashable {
    var rank: Int
    var name: String
    var singer: String
    var id: String { "\(rank)-\(name)" }
}

/// 榜单详情头部（/rank/info → data）
struct RankMeta: Hashable {
    var name: String = ""
    var cover: String = ""
    var banner: String = ""
    var intro: String = ""
}

/// 榜单往期（/rank/vol → data.info[].vols[]）
struct RankVol: Identifiable, Hashable {
    var id: String
    var name: String
    var date: String
    var year: Int
}

/// 榜单卡片：封面 + 榜名 + 更新频率 + 前三首
struct RankCard: Identifiable, Hashable {
    var id: String
    var name: String
    var cover: String
    var update: String
    var playCount: Int
    var group: String
    var songs: [RankSongPreview]
    /// 运营标签，如「有8首上新」（/rank/list 的 extra.resp.rank_tag[].desc）
    var tag: String = ""
    var newTotal: Int = 0
    var allTotal: Int = 0
}

/// 首页轮播（/pc/diantai 里能跳专辑的那些，即飞牛首页那排「新专辑」）
struct BannerItem: Identifiable {
    var id: String
    var title: String
    var image: String
    var link: String
    var albumId: String = ""
}

/// 本机收藏的歌单（只存 id/名称/封面，详情走接口）
struct FavPl: Identifiable, Codable {
    var id: String
    var name: String
    var cover: String
}

/// 歌单分类：大分类 → 小分类
struct TagGroup: Identifiable {
    var id: String
    var name: String
    var children: [TagName]
}

struct TagName: Identifiable {
    var id: String
    var name: String
}

struct PlInfo {
    var name: String = ""
    var cover: String = ""
    var user: String = ""
    var userPic: String = ""
    var intro: String = ""
    var count: Int = 0
    var collects: Int = 0
    var playCount: Int = 0
    var created: String = ""
    var tags: [TagName] = []
}

struct PlPage {
    var info: PlInfo?
    var songs: [Song] = []
    var total: Int = 0
}

struct UserInfo {
    var uid: String = ""
    var name: String = ""
    var pic: String = ""
    var follows: Int = 0
    var fans: Int = 0
}

// MARK: - 评论 / 歌手 / 专辑 / MV / 音频参数

struct CommentItem: Identifiable {
    let id = UUID()
    var user: String
    var avatar: String
    var content: String
    var time: String
    var likes: String
    /// 评论里的图片（有些歌没有）
    var images: [String] = []
    /// 地区（location 或 extdata.city）
    var region: String = ""
    /// 等级/会员角标，例如 Lv.5 / VIP
    var level: String = ""
    /// 楼层评论用：评论 id / 资源 code / 回复数
    var tid: String = ""
    var code: String = ""
    var replies: Int = 0
    /// 楼层评论需要的东西：整串评论的 childrenid
    var thread: String = ""
}

/// 歌曲评论的分类（有图 / 各种标签）
struct CommentClassify: Identifiable, Hashable {
    var id: Int
    var label: String
    var count: Int
}

/// 歌曲评论的热词
struct CommentHotword: Identifiable, Hashable {
    var word: String
    var count: Int
    var id: String { word }
}

struct Album: Identifiable {
    var id: String
    var name: String
    var cover: String
    var singer: String
    var date: String
    var count: Int
    var intro: String = ""
    var language: String = ""
}

/// 刷歌卡片（/brush）：一条推荐 + 一首歌
struct BrushCard: Identifiable {
    var id: String
    var text: String
    var song: Song
    var likes: String
    var comments: String
}

/// 电台频道（/fm/class 里的 fmlist 每一项）
struct FmChannel: Identifiable {
    var id: String
    var name: String
    var cover: String
    var songs: [Song]
}

struct Artist: Identifiable {
    var id: String
    var name: String
    var avatar: String
    var songs: String
    var fans: String
}

struct MvItem: Identifiable {
    var hash: String
    /// 视频详情接口用的 video_id（搜索结果的 MvID）
    var mvId: String
    var name: String
    var singer: String
    var cover: String
    var duration: Int
    var id: String { hash }
}

/// MV 详情（/video/detail）：详情页头部和封面兜底都用它
struct MvDetail {
    var id: String = ""
    var name: String = ""
    var singer: String = ""
    var cover: String = ""
    var intro: String = ""
    var publishDate: String = ""
    var duration: Int = 0
    var playCount: Int = 0
}

struct AudioInfo {
    var bitrate128: Int = 0
    var bitrate320: Int = 0
    var bitrateFlac: Int = 0
    var size128: Double = 0
    var size320: Double = 0
    var sizeFlac: Double = 0
    var language: String = ""
}

struct RankRow: Identifiable {
    let id = UUID()
    var platform: String
    var rank: Int
    var date: String
}

extension Song {
    /// 分享到「青岑音乐」自己的分享页（页面上有歌名、歌手、封面和下载入口）
    var shareURL: URL? {
        var c = URLComponents(string: "https://dl.cunc.top/share/song.html")
        c?.queryItems = [
            URLQueryItem(name: "n", value: name),
            URLQueryItem(name: "s", value: singer),
            URLQueryItem(name: "h", value: hash),
            URLQueryItem(name: "c", value: cover.hasPrefix("http") ? cover : ""),
        ]
        return c?.url
    }
}

struct SongRank {
    var platformNum: Int = 0
    var platformTotal: Int = 0
    var title1: String = ""
    var title2: String = ""
    var rows: [RankRow] = []
}

// MARK: - JSON 取值（对应安卓端 J.*）

typealias JO = [String: Any]

func sval(_ o: JO?, _ keys: String...) -> String {
    guard let o = o else { return "" }
    for k in keys {
        guard let v = o[k], !(v is NSNull) else { continue }
        if let s = v as? String, !s.isEmpty, s != "0" { return s }
        if let n = v as? NSNumber { let s = n.stringValue; if s != "0" { return s } }
    }
    return ""
}

func ival(_ o: JO?, _ keys: String...) -> Int {
    guard let o = o else { return 0 }
    for k in keys {
        guard let v = o[k], !(v is NSNull) else { continue }
        if let n = v as? NSNumber { return n.intValue }
        if let s = v as? String, let n = Int(s) { return n }
    }
    return 0
}

func dbval(_ o: JO?, _ keys: String...) -> Double {
    guard let o = o else { return 0 }
    for k in keys {
        guard let v = o[k], !(v is NSNull) else { continue }
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String, let n = Double(s) { return n }
    }
    return 0
}

func oval(_ o: JO?, _ key: String) -> JO? {
    guard let v = o?[key], let d = v as? JO else { return nil }
    return d
}

func jarr(_ o: JO?, _ key: String) -> [Any]? {
    return o?[key] as? [Any]
}

func jobjs(_ o: JO?, _ key: String) -> [JO] {
    guard let a = jarr(o, key) else { return [] }
    return a.compactMap { $0 as? JO }
}

extension Optional where Wrapped == [Any] {
    func orEmpty() -> [Any] { self ?? [] }
}

func coverURL(_ raw: String, size: String = "480") -> String {
    if raw.isEmpty { return "" }
    var u = raw.replacingOccurrences(of: "{size}", with: size)
    if u.hasPrefix("http://") && !u.contains("192.168.") {
        u = "https://" + u.dropFirst(7)
    }
    return u
}

/// 大图封面（歌单头图这类满屏大图用，避免 480 的小图放大后糊成色块）
/// 酷狗图片地址形如 http://c1.kgimg.com/custom/480/2024.../x.jpg，把尺寸段换成 1080 即可
func coverBig(_ url: String, size: String = "1080") -> String {
    guard !url.isEmpty else { return url }
    let patterns = ["/(custom|soft|softhead|collection)/(\\d+)/"]
    for p in patterns {
        guard let re = try? NSRegularExpression(pattern: p) else { continue }
        let range = NSRange(url.startIndex..<url.endIndex, in: url)
        let out = re.stringByReplacingMatches(in: url, range: range, withTemplate: "/$1/\(size)/")
        if out != url { return out }
    }
    return coverURL(url, size: size)
}

func cleanName(_ raw: String, _ singer: String) -> String {
    var n = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let low = n.lowercased()
    for ext in [".mp3", ".flac", ".m4a"] where low.hasSuffix(ext) {
        if let dot = n.lastIndex(of: ".") { n = String(n[n.startIndex..<dot]) }
    }
    if !singer.isEmpty, n.contains("-") {
        let parts = n.components(separatedBy: " - ")
        if parts.count == 2 {
            let norm: (String) -> String = { $0.replacingOccurrences(of: "、", with: "/")
                .replacingOccurrences(of: "，", with: "/")
                .replacingOccurrences(of: ",", with: "/")
                .replacingOccurrences(of: " ", with: "").lowercased() }
            if norm(parts[0]) == norm(singer) { n = parts[1] }
            else if norm(parts[1]) == norm(singer) { n = parts[0] }
        }
    }
    return n
}

func secOf(_ v: Int) -> Int {
    if v <= 0 { return 0 }
    if v >= 10_000 { return Int((Double(v) / 1000.0).rounded()) }
    return v
}

// MARK: - 接口

final class Api {
    static let shared = Api()
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 15
        c.httpAdditionalHeaders = ["User-Agent": "Qcmusic/0.1"]
        return URLSession(configuration: c)
    }()

    private var cookie: String { Store.shared.cookie }

    func get(_ path: String, _ params: [String: String] = [:], _ cb: @escaping (JO?) -> Void) {
        let guest = !Store.shared.loggedIn
        let cacheable = isCacheable(path)
        let key = ResponseCache.shared.key(path: path, params: params, guest: guest,
                                           identity: guest ? "" : Store.shared.userId)

        // 新鲜缓存直接返回，避免每次冷启动把首页/列表接口全部重拉一遍
        if cacheable, let cached = ResponseCache.shared.load(key, maxAge: ResponseCache.freshAge) {
            DispatchQueue.main.async { cb(cached) }
            return
        }

        // 过期缓存先顶上，网络回来后再覆盖；分页第 2 页起不预放，避免列表重复追加
        let paged = params["page"].map { $0 != "1" } ?? false
        let stale = cacheable && !paged ? ResponseCache.shared.load(key) : nil
        if let stale = stale {
            DispatchQueue.main.async { cb(stale) }
        }

        request(path, params, guest: guest) { o in
            if let o = o, cacheable {
                ResponseCache.shared.save(o, key: key)
                cb(o)
            } else if stale == nil {
                // 有 stale 时请求前已经回调过，失败不再重复
                cb(o)
            }
        }
    }

    /// 登录、验证码、注册这类接口不缓存，避免把一次性结果当成常态
    private func isCacheable(_ path: String) -> Bool {
        let p = path.lowercased()
        return !(p.hasPrefix("/login") || p.contains("captcha") ||
                 p.contains("register") || p.contains("/sms") || p.contains("/third") ||
                 p.hasSuffix("/url"))
    }

    private func request(_ path: String, _ params: [String: String], guest: Bool, _ cb: @escaping (JO?) -> Void) {
        // 请求参数和登录 Cookie 都放进加密信封，URL 里不再出现任何接口参数
        let payload: [String: Any] = [
            "path": path,
            "params": params,
            "cookie": guest ? "" : cookie
        ]
        let sealed: Gateway.Sealed
        do {
            sealed = try Gateway.seal(payload)
        } catch {
            cb(nil)
            return
        }
        let env = sealed.env
        let raw = Store.shared.baseUrl.trimmingCharacters(in: .whitespaces)
        let root = raw.isEmpty ? Gateway.base : raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: root + Gateway.path),
              let body = try? JSONEncoder().encode(env) else {
            cb(nil)
            return
        }
        var req = URLRequest(url: url, timeoutInterval: 120)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Store.guestKey, forHTTPHeaderField: "X-Guest-Key")
        req.httpBody = body
        session.dataTask(with: req) { data, _, _ in
            var obj: JO?
            if let data = data,
               let env = try? JSONDecoder().decode(Gateway.Envelope.self, from: data),
               let plain = try? Gateway.open(env, respKey: sealed.respKey),
               let raw = try? JSONSerialization.jsonObject(with: plain),
               let o = raw as? JO {
                // 登录接口的 Set-Cookie 由网关塞进密文里返回
                if let lines = o["setCookie"] as? [String], !lines.isEmpty {
                    // Cookie 属于 Store 的 @Published 状态，必须主线程合并
                    DispatchQueue.main.async { self.mergeCookies(lines) }
                }
                if let j = o["json"] as? JO {
                    obj = j
                } else if let t = o["text"] as? String,
                          let d = t.data(using: .utf8),
                          let rawText = try? JSONSerialization.jsonObject(with: d),
                          let parsed = rawText as? JO {
                    obj = parsed
                }
            }
            DispatchQueue.main.async { cb(obj) }
        }.resume()
    }

    private func mergeCookies(_ lines: [String]) {
        var map: [String: String] = [:]
        var order: [String] = []
        for part in cookie.split(separator: ";") {
            let seg = part.trimmingCharacters(in: .whitespaces)
            guard let i = seg.firstIndex(of: "=") else { continue }
            let k = String(seg[seg.startIndex..<i])
            map[k] = String(seg[seg.index(after: i)...])
            order.append(k)
        }
        for line in lines {
            // 一条 Set-Cookie 里可能塞了多个 cookie，按逗号粗切
            for chunk in line.components(separatedBy: ", ") {
                let first = chunk.split(separator: ";").first.map(String.init) ?? ""
                guard let i = first.firstIndex(of: "=") else { continue }
                let k = String(first[first.startIndex..<i]).trimmingCharacters(in: .whitespaces)
                if k.isEmpty { continue }
                if map[k] == nil { order.append(k) }
                map[k] = String(first[first.index(after: i)...])
            }
        }
        let built = order.compactMap { k in map[k].map { "\(k)=\($0)" } }.joined(separator: ";")
        guard built != cookie, !built.isEmpty else { return }
        Store.shared.cookie = built
    }

    // MARK: 登录

    func login(token: String, userid: String, _ cb: @escaping (Bool, String) -> Void) {
        Store.shared.cookie = ""
        request("/login/token", ["token": token, "userid": userid], guest: false) { o in
            guard let o = o, let data = oval(o, "data") else {
                cb(false, "登录失败，检查 token 与 userid")
                return
            }
            let uid = sval(data, "userid")
            Store.shared.userId = uid.isEmpty ? userid : uid
            self.userDetail(uid: Store.shared.userId) { u in
                if let u = u {
                    Store.shared.nickname = u.name
                    Store.shared.avatar = u.pic
                }
                cb(true, "")
            }
        }
    }

    func userDetail(uid: String, _ cb: @escaping (UserInfo?) -> Void) {
        get("/user/detail", ["userid": uid]) { o in
            guard let o = o, let d = oval(o, "data") else {
                cb(nil)
                return
            }
            var info = UserInfo()
            info.uid = sval(d, "userid")
            info.name = sval(d, "nickname", "username")
            info.pic = coverURL(sval(d, "pic", "user_pic"), size: "240")
            info.follows = ival(d, "follow_count", "follows")
            info.fans = ival(d, "fans_count", "fans")
            cb(info)
        }
    }

    // MARK: 歌单 / 榜单

    /// 歌单广场 / 首页编辑精选：和飞牛一样走 top_playlist（/top/playlist + category_id）
    func playlists(categoryId: String = "0", page: Int = 1, size: Int = 12,
                   _ cb: @escaping ([Tile]) -> Void) {
        get("/top/playlist", ["category_id": categoryId, "page": "\(page)", "pagesize": "\(size)"]) { o in
            let arr = jobjs(oval(o, "data"), "special_list").isEmpty
                ? jobjs(o, "special_list") : jobjs(oval(o, "data"), "special_list")
            // 服务端会无视 pagesize 一次吐 40 条，这里本地截断到需要的条数
            cb(Array(arr.compactMap { self.mapTile($0) }.prefix(size)))
        }
    }

    func ranks(_ cb: @escaping ([Tile]) -> Void) {
        get("/rank/list") { o in
            cb(jobjs(oval(o, "data"), "info").compactMap { it in
                let id = sval(it, "rankid")
                if id.isEmpty { return nil }
                let plays = ival(it, "play_times")
                let freq = ival(it, "update_frequency_type")
                var sub = ""
                if plays > 0 { sub = "播放 " + numText(plays) }
                if freq == 1 { sub += sub.isEmpty ? "实时" : " · 实时" }
                if sub.isEmpty { sub = "榜单" }
                return Tile(
                    id: id,
                    name: sval(it, "rankname"),
                    cover: coverURL(sval(it, "album_img_9", "img_9", "imgurl"), size: "320"),
                    sub: sub,
                    kind: 2,
                    extra: sval(it, "rank_cid"),
                    group: "\(ival(it, "classify"))"
                )
            })
        }
    }

    /// 榜单卡片（带前三首）：/rank/list?withsong=1 → data.info[].songinfo
    func rankCards(_ cb: @escaping ([RankCard]) -> Void) {
        get("/rank/list", ["withsong": "1"]) { o in
            var out: [RankCard] = []
            for it in jobjs(oval(o, "data"), "info") {
                let id = sval(it, "rankid")
                guard !id.isEmpty else { continue }
                // update_frequency 形如「每天 / 周四 / 每周四更新 / 工作日 / 周五凌晨更新周榜」，有的为空
                let freq = sval(it, "update_frequency")
                let update = freq.isEmpty ? ""
                    : (freq.contains("更新") ? freq
                       : (freq == "每天" ? "每日更新"
                          : (freq.hasPrefix("周") ? "每" + freq + "更新" : freq + "更新")))
                var songs: [RankSongPreview] = []
                for (i, sg) in jobjs(it, "songinfo").prefix(3).enumerated() {
                    let name = sval(sg, "songname", "name")
                    guard !name.isEmpty else { continue }
                    songs.append(RankSongPreview(rank: i + 1, name: name, singer: sval(sg, "author")))
                }
                // extra.resp 里有上新数、全部曲目数和运营标签
                let resp = oval(oval(it, "extra"), "resp")
                let newTotal = ival(resp, "new_total")
                var tag = sval(jobjs(resp, "rank_tag").first, "desc")
                if tag.isEmpty && newTotal > 0 { tag = "有\(newTotal)首上新" }
                out.append(RankCard(id: id,
                                    name: sval(it, "rankname"),
                                    cover: coverURL(sval(it, "album_img_9", "img_9", "imgurl"), size: "320"),
                                    update: update,
                                    playCount: ival(it, "play_times"),
                                    group: "\(ival(it, "classify"))",
                                    songs: songs,
                                    tag: tag,
                                    newTotal: newTotal,
                                    allTotal: ival(resp, "all_total")))
            }
            cb(out)
        }
    }

    /// 新碟上架：/top/album 的 华语 / 欧美 / 日韩 / 韩国 四组，按上架顺序去重
    func newAlbums(_ cb: @escaping ([Album]) -> Void) {
        get("/top/album") { o in
            let d = oval(o, "data")
            var out: [Album] = []
            var seen = Set<String>()
            for key in ["chn", "eur", "jpn", "kor"] {
                for it in jobjs(d, key) {
                    let id = sval(it, "albumid")
                    if id.isEmpty || seen.contains(id) { continue }
                    seen.insert(id)
                    let date = sval(it, "publishtime")
                    out.append(Album(
                        id: id,
                        name: sval(it, "albumname"),
                        cover: coverURL(sval(it, "imgurl")),
                        singer: sval(it, "singername"),
                        date: String(date.prefix(10)),
                        count: ival(it, "songcount"),
                        intro: sval(it, "intro")
                    ))
                }
            }
            cb(out)
        }
    }

    /// 榜单详情头部：榜名、头图、banner、介绍
    func rankMeta(rankid: String, _ cb: @escaping (RankMeta) -> Void) {
        get("/rank/info", ["rankid": rankid]) { o in
            let d = oval(o, "data")
            var m = RankMeta()
            m.name = sval(d, "rankname")
            m.cover = coverURL(sval(d, "imgurl", "album_img_9"), size: "480")
            m.banner = coverURL(sval(d, "bannerurl", "banner_9", "share_bg"), size: "1080")
            m.intro = sval(d, "intro")
            cb(m)
        }
    }

    /// 榜单往期列表：年 → 期（volid 当 rank_cid 传回 /rank/audio 就能取那一期）
    func rankVols(rankid: String, _ cb: @escaping ([RankVol]) -> Void) {
        get("/rank/vol", ["rankid": rankid]) { o in
            var out: [RankVol] = []
            for y in jobjs(oval(o, "data"), "info") {
                let year = ival(y, "year")
                for v in jobjs(y, "vols") {
                    let id = sval(v, "volid")
                    guard !id.isEmpty else { continue }
                    out.append(RankVol(id: id,
                                       name: sval(v, "volname", "voltitle"),
                                       date: sval(v, "outer_text", "voltime"),
                                       year: year))
                }
            }
            cb(out)
        }
    }

    func rankSongs(rankid: String, cid: String, page: Int = 1, _ cb: @escaping ([Song]) -> Void) {
        get("/rank/audio", ["rankid": rankid, "rank_cid": cid, "page": "\(page)", "pagesize": "100"]) { o in
            cb(self.songList(jobjs(oval(o, "data"), "songlist")) { self.mapRank($0) })
        }
    }

    func playlistPage(id: String, page: Int = 1, size: Int = 60, _ cb: @escaping (PlPage) -> Void) {
        get("/playlist/track/all", ["id": id, "page": "\(page)", "pagesize": "\(size)"]) { o in
            let data = oval(o, "data")
            var out = PlPage()
            if let li = oval(data, "list_info") {
                var info = PlInfo()
                info.name = sval(li, "name", "specialname")
                info.cover = coverURL(sval(li, "pic", "imgurl"))
                info.user = sval(li, "list_create_username", "nickname")
                info.userPic = coverURL(sval(li, "create_user_pic"), size: "120")
                info.intro = sval(li, "intro")
                info.count = ival(li, "count")
                info.collects = ival(li, "collect_total")
                info.playCount = ival(li, "play_count", "play_total")
                info.created = sval(li, "publish_date")
                if info.created.isEmpty {
                    let ts = ival(li, "create_time")
                    if ts > 0 {
                        let f = DateFormatter()
                        f.dateFormat = "yyyy-MM-dd"
                        info.created = f.string(from: Date(timeIntervalSince1970: TimeInterval(ts)))
                    }
                }
                info.tags = jobjs(li, "musiclib_tags").compactMap { t in
                    let tid = sval(t, "tag_id"), tn = sval(t, "tag_name")
                    return (tid.isEmpty || tn.isEmpty) ? nil : TagName(id: tid, name: tn)
                }
                out.info = info
            }
            out.songs = self.songList(jobjs(data, "songs")) { self.mapPlaylist($0) }
            out.total = ival(data, "count")
            cb(out)
        }
    }

    func myPlaylists(_ cb: @escaping ([Tile]) -> Void) {
        get("/user/playlist", ["page": "1", "pagesize": "50"]) { o in
            let list = jobjs(oval(o, "data"), "info")
            cb(list.compactMap { p in
                let id = sval(p, "global_collection_id", "specialid", "listid")
                if id.isEmpty { return nil }
                let n = ival(p, "song_count", "count")
                return Tile(
                    id: id,
                    name: sval(p, "specialname", "name"),
                    cover: coverURL(sval(p, "imgurl", "flexible_cover", "pic")),
                    sub: n > 0 ? "\(n) 首" : "歌单",
                    kind: 1
                )
            })
        }
    }

    // MARK: 搜索

    func searchSongs(_ kw: String, page: Int = 1, _ cb: @escaping ([Song]) -> Void) {
        get("/search", ["keywords": kw, "type": "song", "page": "\(page)", "pagesize": "40"]) { o in
            cb(self.songList(jobjs(oval(o, "data"), "lists")) { self.mapSearch($0) })
        }
    }

    func searchPlaylists(_ kw: String, page: Int = 1, _ cb: @escaping ([Tile]) -> Void) {
        get("/search", ["keywords": kw, "type": "special", "page": "\(page)", "pagesize": "30"]) { o in
            cb(jobjs(oval(o, "data"), "lists").compactMap { p in
                let id = sval(p, "gid", "global_collection_id", "specialid")
                if id.isEmpty { return nil }
                let n = ival(p, "song_count")
                return Tile(
                    id: id,
                    name: sval(p, "specialname"),
                    cover: coverURL(sval(p, "img", "imgurl")),
                    sub: n > 0 ? "\(n) 首" : "歌单",
                    kind: 1
                )
            })
        }
    }

    func hotWords(_ cb: @escaping ([String]) -> Void) {
        get("/search/hot") { o in
            let first = jobjs(oval(o, "data"), "list").first
            cb(jobjs(first, "keywords").compactMap { sval($0, "keyword", "name").isEmpty ? nil : sval($0, "keyword", "name") })
        }
    }

    // MARK: 播放地址 / 歌词

    func songUrl(hash: String, _ cb: @escaping (String?) -> Void) {
        let chain: [String]
        switch Store.shared.quality {
        case "128": chain = ["128"]
        case "320": chain = ["320", "128"]
        case "flac": chain = ["flac", "320", "128"]
        default: chain = ["flac", "320", "128"]
        }
        tryQuality(hash, chain, 0, cb)
    }

    private func tryQuality(_ hash: String, _ chain: [String], _ at: Int, _ cb: @escaping (String?) -> Void) {
        if at >= chain.count {
            cb(nil)
            return
        }
        get("/song/url", ["hash": hash, "quality": chain[at]]) { o in
            let status = ival(o, "status")
            var url = ""
            if let a = jarr(o, "url"), let first = a.first as? String { url = first }
            if status == 1, url.hasPrefix("http") {
                cb(url)
            } else {
                self.tryQuality(hash, chain, at + 1, cb)
            }
        }
    }

    /// 歌词回调：(歌词明文, 是否为 KRC 逐字格式)
    /// 歌词搜索按 mixSongId（mixsongid/ID）关联；为空候选时再按「歌名 歌手」兜底重试一次
    func lyric(hash: String, mixSongId: String?, albumAudioId: String, name: String, singer: String, duration: Int, _ cb: @escaping (String, Bool) -> Void) {
        let aid = (mixSongId?.isEmpty == false ? mixSongId : albumAudioId) ?? albumAudioId
        searchLyric(hash: hash, aid: aid, keyword: "", name: name, singer: singer, duration: duration, cb: cb)
    }

    private func searchLyric(hash: String, aid: String, keyword: String, name: String, singer: String, duration: Int, cb: @escaping (String, Bool) -> Void) {
        var params: [String: String] = [
            "hash": hash, "album_audio_id": aid,
            "duration": "\(duration * 1000)", "man": "no", "client": "android",
        ]
        if !keyword.isEmpty { params["keyword"] = keyword }
        get("/search/lyric", params) { o in
            let cands = jobjs(o, "candidates").isEmpty ? jobjs(oval(o, "data"), "candidates") : jobjs(o, "candidates")
            guard let first = cands.first else {
                // hash/aid 没匹配到时，用歌名+歌手再搜一次
                if keyword.isEmpty {
                    let kw = [name, singer].filter { !$0.isEmpty }.joined(separator: " ")
                    if !kw.isEmpty {
                        self.searchLyric(hash: hash, aid: aid, keyword: kw, name: name, singer: singer, duration: duration, cb: cb)
                        return
                    }
                }
                cb("", false)
                return
            }
            let id = sval(first, "id", "lyric_id")
            let key = sval(first, "accesskey", "access_key")
            // 先取 KRC 逐字歌词，解密失败再兜底 LRC
            self.fetchLyricRaw(id: id, key: key, fmt: "krc") { raw in
                // 服务端直接回明文 KRC（行头 [起,持续] + <偏移,时长>字块）时直接用
                if raw.contains("<") && raw.contains("]") {
                    cb(raw, true)
                    return
                }
                if let krc = self.decryptKrc(raw), !krc.isEmpty {
                    cb(krc, true)
                    return
                }
                self.fetchLyricRaw(id: id, key: key, fmt: "lrc") { lrc in
                    cb(lrc, false)
                }
            }
        }
    }

    private func fetchLyricRaw(id: String, key: String, fmt: String, _ cb: @escaping (String) -> Void) {
        // decode=true 时服务端直接返回解码后的明文（decodeContent），优先取它；
        // 拿不到再回退本地解密 / base64 解码
        get("/lyric", ["id": id, "accesskey": key, "fmt": fmt, "decode": "true"]) { b in
            var text = (b?["decodeContent"] as? String) ?? (b?["lyric"] as? String) ?? (b?["lrc"] as? String) ?? ""
            if text.isEmpty, let c = b?["content"] as? String {
                // LRC 的 content 是 base64；KRC 保持密文交给 decryptKrc 处理
                text = fmt == "lrc" ? (c.contains("[") ? c : Self.decodeB64(c)) : c
            }
            cb(text)
        }
    }

    /// base64 解码（LRC content 用）
    private static func decodeB64(_ s: String) -> String {
        let t = s.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
        guard let d = Data(base64Encoded: t, options: .ignoreUnknownCharacters) else { return "" }
        return String(data: d, encoding: .utf8) ?? ""
    }

    /// KRC 解密：base64 → 跳过 4 字节魔数 krc1 → 16 字节 key 循环异或 → zlib 解压 → UTF-8
    private func decryptKrc(_ base64: String) -> String? {
        guard let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters),
              data.count > 4 else { return nil }
        let magic: [UInt8] = [0x6b, 0x72, 0x63, 0x31] // krc1
        guard data.subdata(in: 0..<4) == Data(magic) else { return nil }
        let key: [UInt8] = [64, 71, 97, 119, 94, 50, 116, 71, 81, 54, 49, 45, 206, 210, 110, 105]
        let body = [UInt8](data.subdata(in: 4..<data.count))
        var xored = [UInt8](repeating: 0, count: body.count)
        for i in 0..<body.count { xored[i] = body[i] ^ key[i % 16] }
        let xoredData = Data(xored)
        let inflated = try? NSData(data: xoredData).decompressed(using: .zlib)
        guard let inflated,
              let plain = String(data: inflated as Data, encoding: .utf8),
              !plain.isEmpty else { return nil }
        return plain
    }

    // MARK: - 私人电台

    func personalFm(_ cb: @escaping ([Song]) -> Void) {
        get("/personal/fm", ["mode": "normal", "p": "1", "n": "10"]) { o in
            let raw = jobjs(oval(o, "data"), "song_list")
            let list: [Song] = raw.compactMap { it in
                let hash = sval(it, "hash")
                let name = sval(it, "songname", "filename")
                let singer = sval(it, "author_name")
                guard !hash.isEmpty, !name.isEmpty else { return nil }
                return Song(
                    hash: hash,
                    name: cleanName(name, singer),
                    singer: singer,
                    album: sval(it, "album_name"),
                    duration: secOf(ival(it, "time_length", "timelength")),
                    cover: coverURL(sval(it, "sizable_cover", "cover"), size: "480"),
                    albumAudioId: sval(it, "mixsongid"),
                    mixSongId: sval(it, "mixsongid", "MixSongID", "ID"),
                    albumId: sval(it, "album_id")
                )
            }
            cb(list)
        }
    }

    // MARK: - 新歌速递 / 歌手列表 / 分类标签（首页对齐飞牛）

    func newSongs(page: Int = 1, size: Int = 30, _ cb: @escaping ([Song]) -> Void) {
        get("/newsong/recommend", ["page": "\(page)", "pagesize": "\(size)"]) { o in
            cb(jobjs(oval(o, "data"), "info").compactMap { it -> Song? in
                let hash = sval(it, "hash")
                let name = sval(it, "songname", "filename")
                let singer = sval(it, "singername")
                guard !hash.isEmpty, !name.isEmpty else { return nil }
                return Song(
                    hash: hash,
                    name: cleanName(name, singer),
                    singer: singer,
                    album: sval(it, "remark"),
                    duration: secOf(ival(it, "duration", "timelength")),
                    cover: coverURL(sval(it, "cover", "sizable_cover")),
                    albumAudioId: sval(it, "album_audio_id", "albumid", "album_id"),
                    mixSongId: sval(it, "album_audio_id", "mixsongid", "MixSongID", "ID"),
                    albumId: sval(it, "album_id")
                )
            })
        }
    }

    /// 新歌速递（地区分组：华语/欧美/韩国/日本/全部）
    func newSongs(area: NewSongArea, page: Int = 1, size: Int = 30, _ cb: @escaping ([Song]) -> Void) {
        get("/top/song", ["tab": area.rawValue, "page": "\(page)", "pagesize": "\(size)"]) { o in
            let arr = (o?["data"] as? [Any]) ?? []
            cb(arr.compactMap { it in
                guard let it = it as? JO else { return nil }
                let hash = sval(it, "hash")
                let name = sval(it, "songname", "filename")
                var singer = sval(it, "author_name", "singername")
                if singer.isEmpty, let au = (it["authors"] as? [Any])?.first as? JO {
                    singer = sval(au, "author_name")
                }
                guard !hash.isEmpty, !name.isEmpty else { return nil }
                return Song(
                    hash: hash,
                    name: cleanName(name, singer),
                    singer: singer,
                    album: sval(it, "album_name", "remark"),
                    duration: secOf(ival(it, "timelength", "duration", "timelength_high")),
                    cover: coverURL(sval(it, "album_sizable_cover", "cover", "sizable_cover")),
                    albumAudioId: sval(it, "album_audio_id", "audio_id", "albumid"),
                    mixSongId: sval(it, "album_audio_id", "mixsongid", "MixSongID", "ID"),
                    albumId: sval(it, "album_id", "albumid")
                )
            })
        }
    }

    /// /singer/list 返回的是「分组」，每组里才是歌手数组
    func singers(page: Int = 1, size: Int = 30, category: Int = 1,
                _ cb: @escaping ([Artist]) -> Void) {
        get("/singer/list", ["singercategory": "\(category)", "page": "\(page)", "pagesize": "\(size)"]) { o in
            var out: [Artist] = []
            for grp in jobjs(oval(o, "data"), "info") {
                for it in jarr(grp, "singer").orEmpty().compactMap({ $0 as? JO }) {
                    let id = sval(it, "singerid")
                    let name = sval(it, "singername")
                    if id.isEmpty || name.isEmpty { continue }
                    let avatar = sval(it, "imgurl").isEmpty
                        ? sval(oval(it, "dycover"), "first_frame_image")
                        : sval(it, "imgurl")
                    out.append(Artist(
                        id: id,
                        name: name,
                        avatar: coverURL(avatar, size: "240"),
                        songs: numText(ival(it, "songcount")),
                        fans: numText(ival(it, "fanscount"))
                    ))
                }
            }
            cb(out)
        }
    }

    /// 首页轮播：飞牛首页走的是 /pc/diantai，再筛出带 album id 的新专辑横幅
    func heroBanners(_ cb: @escaping ([BannerItem]) -> Void) {
        get("/pc/diantai") { o in
            var out: [(Int, BannerItem)] = []
            for a in jobjs(oval(o, "data"), "data") {
                let title = sval(a, "title")
                let img = sval(a, "code", "img_url")
                let url = sval(a, "url")
                guard !title.isEmpty, !img.isEmpty else { continue }
                let albumId = Api.matchId(url, "album/(?:single|info)/(\\d+)")
                // 外链广告（直播 / HiFi / 活动页）拿不到可播放内容，直接丢掉
                guard !albumId.isEmpty else { continue }
                out.append((ival(a, "sort"), BannerItem(
                    id: sval(a, "id", "title"),
                    title: title,
                    image: img.hasPrefix("http") ? img : "https:" + img,
                    link: url,
                    albumId: albumId
                )))
            }
            cb(out.sorted { $0.0 > $1.0 }.map { $0.1 })
        }
    }

    private static func matchId(_ s: String, _ pattern: String) -> String {
        guard !s.isEmpty, let re = try? NSRegularExpression(pattern: pattern) else { return "" }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 1 else { return "" }
        return ns.substring(with: m.range(at: 1))
    }

    /// 歌单分类标签：大分类（场景/主题/语种…）下挂小分类
    func playlistTags(_ cb: @escaping ([TagGroup]) -> Void) {
        get("/playlist/tags") { o in
            var out: [TagGroup] = []
            for p in jobjs(o, "data") {
                let pid = sval(p, "tag_id"), pn = sval(p, "tag_name")
                if pid.isEmpty || pn.isEmpty { continue }
                let kids: [TagName] = jarr(p, "son").orEmpty().compactMap { c -> TagName? in
                    guard let c = c as? JO else { return nil }
                    let cid = sval(c, "tag_id"), cn = sval(c, "tag_name")
                    if cid.isEmpty || cn.isEmpty { return nil }
                    return TagName(id: cid, name: cn)
                }
                out.append(TagGroup(id: pid, name: pn, children: kids))
            }
            cb(out)
        }
    }

    // MARK: 映射

    private func songList(_ raw: [JO], _ mapper: (JO) -> Song) -> [Song] {
        raw.compactMap { o in
            let s = mapper(o)
            return (s.hash.isEmpty || s.name.isEmpty) ? nil : s
        }
    }

    private func mapSearch(_ o: JO) -> Song {
        let singer = sval(o, "SingerName")
        return Song(
            hash: sval(o, "FileHash"),
            name: cleanName(sval(o, "OriSongName", "FileName", "SongName"), singer),
            singer: singer,
            album: sval(o, "AlbumName"),
            duration: secOf(ival(o, "Duration")),
            cover: coverURL(sval(o, "Image")),
            albumAudioId: sval(o, "MixSongID"),
            mixSongId: sval(o, "MixSongID", "ID", "mixsongid"),
            albumId: sval(o, "AlbumID")
        )
    }

    private func mapPlaylist(_ o: JO) -> Song {
        let singer = jobjs(o, "singerinfo").map { sval($0, "name") }.filter { !$0.isEmpty }.joined(separator: " / ")
        let cover = sval(o, "cover").isEmpty ? sval(oval(o, "trans_param"), "union_cover") : sval(o, "cover")
        let alb = oval(o, "albuminfo")
        return Song(
            hash: sval(o, "hash", "hash_128", "hash_320"),
            name: cleanName(sval(o, "name", "songname", "filename"), singer),
            singer: singer,
            album: sval(alb, "name"),
            duration: secOf(ival(o, "timelen", "timelength")),
            cover: coverURL(cover),
            albumAudioId: sval(o, "album_audio_id", "mixsongid", "add_mixsongid"),
            mixSongId: sval(o, "album_audio_id", "mixsongid", "add_mixsongid", "MixSongID", "ID"),
            albumId: sval(alb, "album_id", "id")
        )
    }

    private func mapRank(_ o: JO) -> Song {
        let info = oval(o, "audio_info")
        let tp = oval(o, "trans_param")
        let alb = oval(o, "album_info")
        return Song(
            hash: sval(info, "hash_128").isEmpty ? sval(o, "hash") : sval(info, "hash_128"),
            name: cleanName(sval(o, "songname", "filename"), sval(o, "author_name")),
            singer: sval(o, "author_name"),
            album: sval(alb, "album_name"),
            duration: secOf(ival(info, "duration_128", "duration")),
            cover: coverURL(sval(tp, "union_cover")),
            albumAudioId: sval(o, "album_audio_id", "mixsongid"),
            mixSongId: sval(o, "album_audio_id", "mixsongid", "MixSongID", "ID"),
            albumId: sval(alb, "album_id"),
            quality: rankQuality(info),
            hasMV: !jobjs(o, "mvdata").isEmpty,
            chartTag: ival(oval(o, "business"), "rank_count") == 0 ? "新上榜" : nil
        )
    }

    /// 榜单行音质小标：有无损给无损，否则 320k 给 HQ
    private func rankQuality(_ info: JO?) -> String? {
        if ival(info, "filesize_flac", "duration_flac") > 0 || !sval(info, "hash_flac").isEmpty {
            return "无损"
        }
        if !sval(info, "hash_320").isEmpty { return "HQ" }
        return nil
    }

    // MARK: - 评论

    private func parseComments(_ o: JO?) -> (Int, [CommentItem]) {
        let data = oval(o, "data")
        var raw = jobjs(o, "list")
        if raw.isEmpty { raw = jobjs(data, "list") }
        if raw.isEmpty { raw = jobjs(o, "data") }
        var count = ival(o, "count")
        if count == 0 { count = ival(data, "count") }
        let list = raw.map { it -> CommentItem in
            var when_ = sval(it, "addtime")
            if when_.count > 10 { when_ = String(when_.prefix(10)) }
            var where_ = sval(it, "location")
            if where_.isEmpty, let ext = it["extdata"] as? String,
               let d = try? JSONSerialization.jsonObject(with: Data(ext.utf8)) as? JO {
                where_ = sval(d, "city")
            }
            let replies = ival(it, "reply_num")
            if replies > 0 {
                when_ = when_.isEmpty ? "\(replies) 条回复" : when_ + " · \(replies) 条回复"
            }
            let likes = ival(oval(it, "like"), "count", "likenum")
            // 图片评论：上游有时给 pics/images 数组，有时在正文里塞 [img:url]
            var pics: [String] = []
            for key in ["pics", "images", "imgs", "pic_list", "picture_list"] {
                for v in jobjs(it, key) {
                    let u = sval(v, "url", "pic", "img", "src")
                    if u.hasPrefix("http") { pics.append(coverURL(u)) }
                }
                if let arr = it[key] as? [String] {
                    pics.append(contentsOf: arr.filter { $0.hasPrefix("http") }.map { coverURL($0) })
                }
            }
            var text = sval(it, "content")
            if let re = try? NSRegularExpression(pattern: "\\[img:([^\\]]+)\\]") {
                let ns = text as NSString
                for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)).reversed() {
                    let u = ns.substring(with: m.range(at: 1))
                    if u.hasPrefix("http") { pics.append(coverURL(u)) }
                    text = ns.replacingCharacters(in: m.range, with: "")
                }
            }
            for key in ["pic", "image", "img"] {
                if let u = it[key] as? String, u.hasPrefix("http") { pics.append(coverURL(u)) }
            }
            var seenPic = Set<String>()
            pics = pics.filter { seenPic.insert($0).inserted }

            let svip = ival(it, "svip_level")
            let vip = ival(it, "vip_type")
            let level = svip > 0 ? "Lv.\(svip)" : (vip > 0 ? "VIP" : "")

            return CommentItem(
                user: sval(it, "user_name"),
                avatar: coverURL(sval(it, "user_pic", "cover"), size: "120"),
                content: text,
                time: when_,
                likes: likes > 0 ? numText(likes) : "",
                images: pics,
                region: where_,
                level: level,
                tid: sval(it, "id", "tid"),
                code: sval(it, "code"),
                replies: max(replies, 0),
                thread: sval(o, "childrenid")
            )
        }
        return (count, list)
    }

    /// 楼层评论（某条评论下的回复）：/comment/floor
    /// special_id 传整串评论的 childrenid，tid 传这条评论自己的 id
    /// resource_type 区分歌单 / 歌曲，否则上游按歌曲的 code 去查歌单楼层会返回空列表
    func floorComments(thread: String, tid: String, resource: String = "music",
                       page: Int = 1, size: Int = 20,
                       _ cb: @escaping ([CommentItem], Bool) -> Void) {
        guard !thread.isEmpty, !tid.isEmpty else { cb([], false); return }
        get("/comment/floor", ["special_id": thread, "tid": tid,
                               "resource_type": resource,
                               "page": "\(page)", "pagesize": "\(size)"]) { o in
            let ok = ival(o, "status") == 1
            cb(self.parseComments(o).1, ok)
        }
    }

    /// 歌单评论：只认 global_collection_id
    func playlistComments(id: String, page: Int = 1, size: Int = 20,
                          _ cb: @escaping (Int, [CommentItem]) -> Void) {
        if id.isEmpty { cb(0, []); return }
        get("/comment/playlist", ["id": id, "page": "\(page)", "pagesize": "\(size)"]) { o in
            let r = self.parseComments(o)
            cb(r.0, r.1)
        }
    }

    /// 歌曲评论：带 show_classify / show_hotword_list，首屏顺手把分类和热词取回来
    func musicComments(albumAudioId: String, page: Int = 1,
                       _ cb: @escaping (Int, [CommentItem], [CommentClassify], [CommentHotword]) -> Void) {
        if albumAudioId.isEmpty { cb(0, [], [], []); return }
        get("/comment/music", ["mixsongid": albumAudioId, "page": "\(page)", "pagesize": "30",
                               "show_classify": "1", "show_hotword_list": "1"]) { o in
            let r = self.parseComments(o)
            var classes: [CommentClassify] = []
            for c in jobjs(o, "classify_list") {
                let label = sval(c, "label")
                guard !label.isEmpty else { continue }
                classes.append(CommentClassify(id: ival(c, "id"), label: label, count: ival(c, "cnt")))
            }
            var words: [CommentHotword] = []
            var seen = Set<String>()
            for w in jobjs(o, "hot_word_list") {
                let t = sval(w, "content", "word", "hot_word")
                guard !t.isEmpty, !seen.contains(t) else { continue }
                seen.insert(t)
                words.append(CommentHotword(word: t, count: ival(w, "count")))
            }
            cb(r.0, r.1, classes, words)
        }
    }

    /// 歌曲评论 - 按分类：/comment/music/classify（type_id 12 = 有图）
    func musicClassifyComments(albumAudioId: String, typeId: Int, page: Int = 1,
                               _ cb: @escaping (Int, [CommentItem]) -> Void) {
        guard !albumAudioId.isEmpty, typeId > 0 else { cb(0, []); return }
        get("/comment/music/classify", ["mixsongid": albumAudioId, "type_id": "\(typeId)",
                                        "page": "\(page)", "pagesize": "30"]) { o in
            let r = self.parseComments(o)
            cb(r.0, r.1)
        }
    }

    /// 歌曲评论 - 按热词：/comment/music/hotword
    func musicHotwordComments(albumAudioId: String, hotWord: String, page: Int = 1,
                              _ cb: @escaping (Int, [CommentItem]) -> Void) {
        guard !albumAudioId.isEmpty, !hotWord.isEmpty else { cb(0, []); return }
        get("/comment/music/hotword", ["mixsongid": albumAudioId, "hot_word": hotWord,
                                       "page": "\(page)", "pagesize": "30"]) { o in
            let r = self.parseComments(o)
            cb(r.0, r.1)
        }
    }

    /// 歌曲评论数：/comment/count（按 hash）
    func commentCount(hash: String, _ cb: @escaping (Int) -> Void) {
        guard !hash.isEmpty else { cb(0); return }
        get("/comment/count", ["hash": hash]) { o in
            var n = ival(o, "count")
            if n == 0, let d = oval(o, "data") { n = ival(d, "count", "comments_num") }
            cb(n)
        }
    }

    // MARK: - 分类歌单（相似推荐）

    private func mapTile(_ p: JO) -> Tile? {
        let id = sval(p, "global_collection_id", "gid", "specialid")
        if id.isEmpty { return nil }
        let n = max(ival(p, "percount", "song_count", "songcount", "count"), 0)
        return Tile(
            id: id,
            name: sval(p, "specialname", "name"),
            cover: coverURL(sval(p, "imgurl", "flexible_cover", "img", "pic")),
            sub: n > 0 ? "\(n) 首" : "精选歌单",
            kind: 1,
            playCount: ival(p, "play_count", "play_total")
        )
    }

    /// 相似歌单 / 按分类取歌单，同样走 category_id
    func playlistsByTag(_ tagId: String, page: Int = 1, size: Int = 14,
                        _ cb: @escaping ([Tile]) -> Void) {
        get("/top/playlist", ["category_id": tagId, "page": "\(page)", "pagesize": "\(size)"]) { o in
            let data = oval(o, "data")
            var arr = jobjs(data, "special_list")
            if arr.isEmpty { arr = jobjs(o, "special_list") }
            cb(arr.compactMap { self.mapTile($0) })
        }
    }

    // MARK: - 歌手 / 专辑 / MV

    func searchAuthors(_ kw: String, page: Int = 1, _ cb: @escaping ([Artist]) -> Void) {
        get("/search", ["keywords": kw, "type": "author", "page": "\(page)", "pagesize": "30"]) { o in
            cb(jobjs(oval(o, "data"), "lists").compactMap { a -> Artist? in
                let id = sval(a, "AuthorId")
                if id.isEmpty { return nil }
                let n = ival(a, "AudioCount")
                return Artist(
                    id: id,
                    name: sval(a, "AuthorName"),
                    avatar: coverURL(sval(a, "Avatar"), size: "240"),
                    songs: n > 0 ? "\(n) 首" : "",
                    fans: numText(ival(a, "FansNum"))
                )
            })
        }
    }

    func searchAlbums(_ kw: String, page: Int = 1, _ cb: @escaping ([Album]) -> Void) {
        get("/search", ["keywords": kw, "type": "album", "page": "\(page)", "pagesize": "30"]) { o in
            cb(jobjs(oval(o, "data"), "lists").compactMap { a -> Album? in
                let id = sval(a, "albumid")
                if id.isEmpty { return nil }
                return Album(
                    id: id,
                    name: sval(a, "albumname"),
                    cover: coverURL(sval(a, "img", "sizable_cover")),
                    singer: sval(a, "singer"),
                    date: sval(a, "publish_time"),
                    count: ival(a, "songcount")
                )
            })
        }
    }

    func searchMvs(_ kw: String, page: Int = 1, _ cb: @escaping ([MvItem]) -> Void) {
        get("/search", ["keywords": kw, "type": "mv", "page": "\(page)", "pagesize": "30"]) { o in
            cb(jobjs(oval(o, "data"), "lists").compactMap { m -> MvItem? in
                let h = sval(m, "MvHash")
                if h.isEmpty { return nil }
                let singer = sval(m, "SingerName")
                return MvItem(
                    hash: h,
                    mvId: sval(m, "MvID"),
                    name: cleanName(sval(m, "MvName", "FileName"), singer),
                    singer: singer,
                    cover: self.mvPic(sval(m, "Pic", "ErectPic")),
                    duration: secOf(ival(m, "Duration"))
                )
            })
        }
    }

    /// 搜索结果只给 `20200620174316264397.jpg` 这种文件名。
    /// 正确的封面地址是 /mvhdpic/480/yyyyMMdd/文件名；之前拼成 /mvpic/文件名，
    /// 酷狗会返回一张同样大小的占位图，所以所有 MV 看起来都没封面。
    private func mvPic(_ raw: String) -> String {
        let p = raw.trimmingCharacters(in: .whitespaces)
        if p.isEmpty { return "" }
        if p.lowercased().hasPrefix("http") { return coverURL(p, size: "480") }

        let path = p.hasPrefix("/") ? String(p.dropFirst()) : p
        let file = path.split(separator: "/").last.map(String.init) ?? path
        let day = String(file.prefix(8))
        if day.count == 8, day.allSatisfy({ $0.isNumber }) {
            return "https://imge.kugou.com/mvhdpic/480/\(day)/\(file)"
        }
        if path.contains("/") {
            return "https://imge.kugou.com/mvthumb/240/\(path)"
        }
        return "https://imge.kugou.com/mvpic/\(path)"
    }

    /// MV 详情：搜索列表只有封面文件名，详情接口能拿到正式封面、简介和播放量。
    func mvDetail(id: String, _ cb: @escaping (MvDetail?) -> Void) {
        guard !id.isEmpty else { cb(nil); return }
        get("/video/detail", ["id": id]) { o in
            guard let d = jobjs(o, "data").first else { cb(nil); return }
            var m = MvDetail()
            m.id = sval(d, "video_id")
            m.name = sval(d, "video_name")
            m.singer = sval(d, "author_name")
            m.cover = coverURL(sval(d, "cover", "hdpic", "erect_hdpic"), size: "480")
            m.intro = sval(d, "intro", "remark", "other_description")
            m.publishDate = sval(d, "publish_date")
            m.duration = secOf(ival(d, "timelength"))
            m.playCount = ival(d, "play_times", "history_heat")
            cb(m)
        }
    }

    /// 搜索联想：边输入边出候选词（/search/suggest）
    func suggest(_ kw: String, _ cb: @escaping ([String]) -> Void) {
        guard !kw.isEmpty else { cb([]); return }
        get("/search/suggest", ["keywords": kw]) { o in
            var out: [String] = []
            for block in jobjs(o, "data") {
                for rec in jobjs(block, "RecordDatas") {
                    let h = sval(rec, "HintInfo", "keyword")
                    if !h.isEmpty, !out.contains(h) { out.append(h) }
                }
            }
            cb(Array(out.prefix(10)))
        }
    }

    /// 歌手详情：粉丝数、简介、MV 数等（/artist/detail）
    func artistDetail(id: String, _ cb: @escaping ([String: Any]?) -> Void) {
        get("/artist/detail", ["id": id]) { o in
            cb(o?["data"] as? [String: Any])
        }
    }

    func artistSongs(id: String, page: Int = 1, _ cb: @escaping ([Song]) -> Void) {
        get("/artist/audios", ["id": id, "page": "\(page)", "pagesize": "60", "sort": "hot"]) { o in
            cb(self.songList(jobjs(o, "data")) { self.mapFlat($0) })
        }
    }

    func artistAlbums(id: String, _ cb: @escaping ([Album]) -> Void) {
        get("/artist/albums", ["id": id, "page": "1", "pagesize": "30"]) { o in
            cb(jobjs(o, "data").compactMap { a -> Album? in
                let aid = sval(a, "album_id")
                if aid.isEmpty { return nil }
                return Album(
                    id: aid,
                    name: sval(a, "album_name"),
                    cover: coverURL(sval(a, "sizable_cover", "cover")),
                    singer: sval(a, "author_name"),
                    date: sval(a, "publish_date"),
                    count: ival(a, "songcount")
                )
            })
        }
    }

    func albumInfo(id: String, _ cb: @escaping (Album?) -> Void) {
        get("/album/detail", ["id": id]) { o in
            let arr = jobjs(o, "data")
            guard let d = arr.first ?? oval(o, "data") else { cb(nil); return }
            cb(Album(
                id: id,
                name: sval(d, "album_name"),
                cover: coverURL(sval(d, "sizable_cover", "cover")),
                singer: sval(d, "author_name"),
                date: sval(d, "publish_date"),
                count: 0,
                intro: sval(d, "intro"),
                language: sval(d, "language")
            ))
        }
    }

    func albumSongs(id: String, _ cb: @escaping ([Song]) -> Void) {
        get("/album/songs", ["id": id]) { o in
            cb(self.songList(jobjs(oval(o, "data"), "songs")) { self.mapAlbum($0) })
        }
    }

    func mvUrl(hash: String, _ cb: @escaping (String?) -> Void) {
        get("/video/url", ["hash": hash]) { o in
            let box = oval(oval(o, "data"), hash.lowercased())
            var url = sval(box, "downurl", "play_url", "url")
            if !url.hasPrefix("http"), let b = jarr(box, "backupdownurl"), let f = b.first as? String {
                url = f
            }
            cb(url.hasPrefix("http") ? url : nil)
        }
    }

    // MARK: - 音频参数 / 歌曲成绩单 / 每日推荐

    func audioInfo(hash: String, _ cb: @escaping (AudioInfo?) -> Void) {
        if hash.isEmpty { cb(nil); return }
        get("/audio", ["hash": hash]) { o in
            guard let d = jobjs(o, "data").first else { cb(nil); return }
            var a = AudioInfo()
            a.bitrate128 = ival(d, "bitrate", "bitrate_128")
            a.bitrate320 = ival(d, "bitrate_320")
            a.bitrateFlac = ival(d, "bitrate_flac")
            a.size128 = dbval(d, "filesize_128", "filesize")
            a.size320 = dbval(d, "filesize_320")
            a.sizeFlac = dbval(d, "filesize_flac")
            a.language = sval(d, "language")
            cb(a)
        }
    }

    func songRanking(albumAudioId: String, _ cb: @escaping (SongRank?) -> Void) {
        if albumAudioId.isEmpty { cb(nil); return }
        get("/song/ranking", ["album_audio_id": albumAudioId]) { o in
            guard let d = oval(o, "data") else { cb(nil); return }
            var r = SongRank()
            r.platformNum = ival(d, "platform_num")
            r.platformTotal = ival(d, "platform_total")
            r.title1 = sval(d, "title1")
            r.title2 = sval(d, "title2")
            r.rows = jobjs(d, "info").compactMap { it -> RankRow? in
                let p = sval(it, "platform_name")
                if p.isEmpty { return nil }
                return RankRow(platform: p, rank: ival(it, "ranking_num"), date: sval(it, "last_time"))
            }
            cb(r)
        }
    }

    func everyday(_ cb: @escaping ([Song]) -> Void) {
        get("/everyday/recommend") { o in
            cb(self.songList(jobjs(oval(o, "data"), "song_list")) { self.mapFlat($0) })
        }
    }

    /// 云端听歌历史：/user/history（需登录；cookie 走 Header）
    func cloudHistory(_ cb: @escaping ([Song]) -> Void) {
        get("/user/history") { o in
            let raw = jobjs(oval(o, "data"), "songs")
            cb(self.songList(raw) { self.mapFlat($0) })
        }
    }

    /// 电台频道歌曲：/fm/songs?fmid=xx&offset=xx，一次 20 首
    func fmSongs(fmid: String, offset: Int = 0, size: Int = 20, _ cb: @escaping ([Song]) -> Void) {
        guard !fmid.isEmpty else { cb([]); return }
        get("/fm/songs", ["fmid": fmid, "offset": "\(offset)", "size": "\(size)"]) { o in
            var raw: [JO] = []
            for g in jobjs(o, "data") { raw.append(contentsOf: jobjs(g, "songs")) }
            if raw.isEmpty { raw = jobjs(o, "songs") }
            cb(self.songList(raw) { self.mapFm($0) })
        }
    }

    /// 电台返回的是「歌手 - 歌名」整串，拆成歌手和歌名
    private func mapFm(_ o: JO) -> Song {
        let full = sval(o, "name", "filename")
        var singer = sval(o, "singername", "author_name")
        var name = full
        if let r = full.range(of: " - ") {
            if singer.isEmpty { singer = String(full[full.startIndex..<r.lowerBound]) }
            name = String(full[r.upperBound...])
        }
        return Song(
            hash: sval(o, "hash", "320hash", "hashflac"),
            name: name,
            singer: singer,
            album: sval(o, "album_name"),
            duration: secOf(ival(o, "time", "320time")),
            cover: coverURL(sval(o, "cover", "union_cover")),
            albumAudioId: sval(o, "album_audio_id", "audio_id"),
            mixSongId: sval(o, "album_audio_id", "audio_id"),
            albumId: sval(o, "album_id")
        )
    }

    /// 猜你喜欢：/recommend/songs（歌曲推荐，一次 30 首）
    func recommendSongs(_ cb: @escaping (String, [Song]) -> Void) {
        get("/recommend/songs", ["page": "1", "pagesize": "30"]) { o in
            let d = oval(o, "data")
            cb(sval(d, "sub_title"),
               self.songList(jobjs(d, "song_list")) { self.mapFlat($0) })
        }
    }

    /// 红心电台：/ai/free/radio/song → data.song_list（和私人 FM 同构）
    func aiFreeRadio(_ cb: @escaping ([Song]) -> Void) {
        get("/ai/free/radio/song") { o in
            cb(self.songList(jobjs(oval(o, "data"), "song_list")) { self.mapFlat($0) })
        }
    }

    /// 红心 / 小众 Radio：mode=normal|small；action=login 拿首批，action=play 带上一首续一批
    func aiRadioSongs(mode: String,
                      action: String = "login",
                      last: Song? = nil,
                      playtime: Int = 0,
                      remain: Int = 0,
                      curMark: String = "",
                      _ cb: @escaping ([Song], String) -> Void) {
        var q = ["mode": mode, "action": action, "remain_songcnt": "\(remain)"]
        if let s = last, !s.hash.isEmpty {
            q["hash"] = s.hash.lowercased()
            if !s.albumAudioId.isEmpty { q["songid"] = s.albumAudioId }
            q["playtime"] = "\(playtime)"
        }
        if !curMark.isEmpty { q["cur_mark"] = curMark }
        get("/ai/free/radio/song", q) { o in
            let d = oval(o, "data")
            cb(self.songList(jobjs(d, "song_list")) { self.mapFlat($0) }, sval(d, "cur_mark"))
        }
    }

    /// 免费听场景列表：/ai/free/scene → scenes[]（tagid 为负的红心 / 小众不在这里取歌）
    func aiScenes(_ cb: @escaping ([AiScene]) -> Void) {
        get("/ai/free/scene") { o in
            var out: [AiScene] = []
            for s in jobjs(oval(o, "data"), "scenes") {
                let name = sval(s, "scene_name")
                guard !name.isEmpty else { continue }
                let id = sval(s, "scene_id")
                out.append(AiScene(id: id.isEmpty ? name : id,
                                   name: name,
                                   tagid: ival(s, "tagid"),
                                   icon: coverURL(sval(s, "icon_url", "home_icon_url"))))
            }
            cb(out)
        }
    }

    /// 场景取歌：/ai/free/scene/song?tagid=&pagesize=，服务端按游标推进，is_end=1 表示没更多了
    func aiSceneSongs(tagid: Int, pagesize: Int = 6, _ cb: @escaping ([Song], Bool) -> Void) {
        guard tagid > 0 else { cb([], true); return }
        get("/ai/free/scene/song", ["tagid": "\(tagid)", "pagesize": "\(pagesize)"]) { o in
            let d = oval(o, "data")
            let songs = self.songList(jobjs(d, "list")) { self.mapFlat($0) }
            cb(songs, ival(d, "is_end") == 1)
        }
    }

    // MARK: - 我的 / 云盘 / 继续播放

    /// 听歌排行：/user/listen → data.lists 是平铺的歌曲（带 listen_count），另有本周/累计次数
    func listenRank(_ cb: @escaping ([Song], Int, Int) -> Void) {
        get("/user/listen") { o in
            let d = oval(o, "data")
            let songs = jobjs(d, "lists").map { it in
                Song(hash: sval(it, "hash", "hash_320", "hash_128"),
                     name: sval(it, "name"),
                     singer: sval(it, "singername", "author_name"),
                     album: sval(it, "album_name"),
                     duration: secOf(ival(it, "duration", "timelen")),
                     cover: coverURL(sval(it, "image")),
                     albumAudioId: sval(it, "album_audio_id"),
                     mixSongId: sval(it, "album_audio_id"),
                     albumId: "")
            }.filter { !$0.hash.isEmpty }
            cb(songs, ival(d, "total_week"), ival(d, "total_history"))
        }
    }

    /// 听歌等级：/user/grade/info → 当前经验、升级所需、完成百分比
    func userGrade(_ cb: @escaping (Int, Int, Int) -> Void) {
        get("/user/grade/info") { o in
            let d = oval(o, "data")
            cb(ival(d, "p_current_point"), ival(d, "p_grade_point"), ival(d, "finish_percent"))
        }
    }

    /// 会员信息：/user/vip/detail → 是否 VIP、类型、到期时间
    func userVip(_ cb: @escaping (Bool, String, String) -> Void) {
        get("/user/vip/detail") { o in
            let d = oval(o, "data")
            let isVip = ival(d, "is_vip") == 1
            let type = ival(d, "vip_type")
            let label: String
            switch type {
            case 1: label = "豪华 VIP"
            case 2: label = "概念版 VIP"
            default: label = isVip ? "VIP" : "普通用户"
            }
            cb(isVip, label, sval(d, "vip_end_time", "m_y_endtime"))
        }
    }

    /// 继续播放：/lastest/songs/listen → 最近在其他设备/本机放过的歌
    func continuePlay(_ cb: @escaping ([Song]) -> Void) {
        get("/lastest/songs/listen") { o in
            let songs = jobjs(oval(o, "data"), "songs").map { self.mapFlat($0) }
                .filter { !$0.hash.isEmpty }
            cb(songs)
        }
    }

    /// 云盘列表：/user/cloud → name 形如「歌手 - 歌名.mp3」，没有封面
    func cloudSongs(_ cb: @escaping ([Song]) -> Void) {
        get("/user/cloud") { o in
            var out: [Song] = []
            var seen = Set<String>()
            for it in jobjs(oval(o, "data"), "list") {
                let hash = sval(it, "hash")
                guard !hash.isEmpty, !seen.contains(hash) else { continue }
                seen.insert(hash)
                let full = sval(it, "name")
                var singer = sval(it, "author_name")
                var name = full
                if let r = full.range(of: " - ") {
                    if singer.isEmpty { singer = String(full[full.startIndex..<r.lowerBound]) }
                    name = String(full[r.upperBound...])
                }
                let dot = name.lastIndex(of: ".")
                if let dot = dot, name.count > 4 { name = String(name[name.startIndex..<dot]) }
                out.append(Song(hash: hash,
                                name: name,
                                singer: singer,
                                album: "云盘",
                                duration: secOf(ival(it, "timelen")),
                                cover: "",
                                albumAudioId: "",
                                albumId: ""))
            }
            cb(out)
        }
    }

    /// 云盘播放地址：/user/cloud/url → data.url
    func cloudURL(hash: String, _ cb: @escaping (String?) -> Void) {
        guard !hash.isEmpty else { cb(nil); return }
        get("/user/cloud/url", ["hash": hash]) { o in
            let d = oval(o, "data")
            let u = sval(d, "url", "backup_url")
            cb(u.isEmpty ? nil : u)
        }
    }

    /// AI 推荐：/ai/recommend?album_audio_id=xxx → data.song_list，按当前歌曲给相近的歌
    func aiRecommend(albumAudioId: String, _ cb: @escaping ([Song]) -> Void) {
        guard !albumAudioId.isEmpty else { cb([]); return }
        get("/ai/recommend", ["album_audio_id": albumAudioId]) { o in
            cb(self.songList(jobjs(oval(o, "data"), "song_list")) { self.mapFlat($0) })
        }
    }

    /// 刷歌：/brush 一页只给 2 张卡，翻页凑一批
    func brushCards(_ cb: @escaping ([BrushCard]) -> Void) {
        var out: [BrushCard] = []
        var seen = Set<String>()
        func page(_ p: Int) {
            get("/brush", ["page": "\(p)", "pagesize": "10"]) { o in
                let d = oval(o, "data")
                for it in jobjs(d, "list") {
                    let s = oval(it, "song") ?? [:]
                    let info = oval(oval(it, "song_extra"), "audio_info")
                    let hash = sval(info, "hash_320", "hash", "hash_128")
                    let name = sval(s, "songname")
                    if hash.isEmpty || name.isEmpty || seen.contains(hash) { continue }
                    seen.insert(hash)
                    out.append(BrushCard(
                        id: sval(it, "id", "song_extra"),
                        text: sval(it, "text"),
                        song: Song(
                            hash: hash,
                            name: name,
                            singer: sval(s, "author_name"),
                            album: "",
                            duration: secOf(ival(info, "timelength")),
                            cover: coverURL(sval(s, "album_cover")),
                            albumAudioId: sval(s, "album_audio_id"),
                            mixSongId: sval(s, "album_audio_id"),
                            albumId: sval(s, "album_id")
                        ),
                        likes: numText(ival(it, "like_total")),
                        comments: numText(ival(it, "comment_total"))
                    ))
                }
                let hasNext = ival(d, "has_next") == 1
                if out.count < 6, hasNext, p < 4 { page(p + 1) } else { cb(out) }
            }
        }
        page(1)
    }

    /// 风格推荐：/everyday/style/recommend → 风格名 + 30 首
    /// tagids 传空时接口给默认标签（华语流行），传 S14、L3、M5 这类 id 可自选
    func styleRecommend(tagids: String = "",
                        _ cb: @escaping (String, [Song], [StyleTagGroup]) -> Void) {
        var q: [String: String] = [:]
        if !tagids.isEmpty { q["tagids"] = tagids }
        get("/everyday/style/recommend", q) { o in
            let d = oval(o, "data")
            let songs = self.songList(jobjs(d, "song_list")) { self.mapFlat($0) }
            var groups: [StyleTagGroup] = []
            for g in jobjs(d, "tag_info") {
                let name = sval(g, "name")
                let tags = jobjs(g, "child").map {
                    StyleTag(id: sval($0, "id"), name: sval($0, "name"))
                }.filter { !$0.id.isEmpty && !$0.name.isEmpty }
                guard !tags.isEmpty else { continue }
                groups.append(StyleTagGroup(id: name.isEmpty ? "\(groups.count)" : name,
                                            name: name, tags: tags))
            }
            cb(sval(d, "title"), songs, groups)
        }
    }

    /// 老调用点用的便捷版，只要风格名和歌
    func styleRecommend(_ cb: @escaping (String, [Song]) -> Void) {
        styleRecommend(tagids: "") { title, songs, _ in cb(title, songs) }
    }

    /// 电台频道：/fm/class → 各分类下的频道（图 + 名称 + 频道歌曲）
    func fmChannels(_ cb: @escaping ([FmChannel]) -> Void) {
        get("/fm/class") { o in
            var out: [FmChannel] = []
            var seen = Set<String>()
            for cls in jobjs(oval(o, "data"), "class_list") {
                for fm in jobjs(cls, "fmlist") {
                    let name = sval(fm, "fmname")
                    let id = sval(fm, "fmid")
                    if name.isEmpty || seen.contains(id) { continue }
                    let songs = self.songList(jobjs(fm, "songlist")) { self.mapFlat($0) }
                    if songs.isEmpty { continue }
                    seen.insert(id)
                    out.append(FmChannel(
                        id: id,
                        name: name,
                        cover: coverURL(sval(fm, "imgurl", "banner")),
                        songs: songs
                    ))
                }
            }
            cb(out)
        }
    }

    // MARK: - 新版字段映射

    private func mapFlat(_ o: JO) -> Song {
        let raw = oval(o, "info") ?? o
        let tp = oval(raw, "trans_param")
        // 历史播放记录里专辑字段叫 albuminfo，别的接口是 album_info
        let alb = oval(raw, "album_info") ?? oval(raw, "albuminfo")
        var cover = sval(tp, "union_cover")
        if cover.isEmpty { cover = sval(raw, "sizable_cover", "cover", "album_sizable_cover") }
        var singer = sval(raw, "author_name", "singername")
        if singer.isEmpty {
            singer = jobjs(raw, "singerinfo")
                .map { sval($0, "name") }
                .filter { !$0.isEmpty }
                .joined(separator: " / ")
        }
        let albName = sval(alb, "album_name")
        let albId = sval(alb, "album_id")
        return Song(
            hash: sval(raw, "hash", "hash_128", "hash_320", "hash_flac"),
            name: cleanName(sval(raw, "songname", "name", "audio_name", "filename"), singer),
            singer: singer,
            album: albName.isEmpty ? sval(raw, "album_name") : albName,
            duration: secOf(ival(raw, "timelength", "timelen", "time_length", "timelength_320")),
            cover: coverURL(cover),
            albumAudioId: sval(raw, "album_audio_id", "mixsongid", "audio_id"),
            mixSongId: sval(raw, "album_audio_id", "mixsongid", "MixSongID", "ID"),
            albumId: albId.isEmpty ? sval(raw, "album_id") : albId
        )
    }

    private func mapAlbum(_ o: JO) -> Song {
        let base = oval(o, "base")
        let info = oval(o, "audio_info")
        let alb = oval(o, "album_info")
        let tp = oval(o, "trans_param")
        let singer = sval(base, "author_name")
        let tpCover = sval(tp, "union_cover")
        return Song(
            hash: sval(info, "hash", "hash_128", "hash_320"),
            name: cleanName(sval(base, "audio_name"), singer),
            singer: singer,
            album: sval(alb, "album_name"),
            duration: secOf(ival(info, "duration", "duration_128")),
            cover: coverURL(tpCover.isEmpty ? sval(alb, "cover") : tpCover),
            albumAudioId: sval(base, "album_audio_id"),
            mixSongId: sval(base, "album_audio_id", "mixsongid", "MixSongID", "ID"),
            albumId: sval(base, "album_id")
        )
    }
}

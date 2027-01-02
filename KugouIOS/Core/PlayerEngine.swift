import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit
import NukeUI
import SwiftUIIntrospect

import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit
import NukeUI

// MARK: - 歌词

/// 逐字歌词里的一个字（KRC），offset/duration 相对行起始，单位秒
struct LyricChar {
    var offset: Double
    var duration: Double
    var text: String
}

struct LyricLine: Identifiable {
    let id = UUID()
    var time: Double
    var text: String
    /// 字级时间；LRC 兜底时为 nil，按整行高亮
    var chars: [LyricChar]? = nil
    /// KRC 行头里的行时长；普通 LRC 为 nil
    var duration: Double? = nil
}

/// LRC 解析：一行可带多个时间标签
func parseLrc(_ raw: String) -> [LyricLine] {
    var out: [LyricLine] = []
    for line in raw.components(separatedBy: "\n") {
        var rest = line.trimmingCharacters(in: .whitespaces)[...]
        var times: [Double] = []
        while rest.hasPrefix("["), let close = rest.firstIndex(of: "]") {
            let tag = String(rest[rest.index(after: rest.startIndex)..<close])
            if let t = mmssToSec(tag) { times.append(t) }
            rest = rest[rest.index(after: close)...]
        }
        let text = String(rest).trimmingCharacters(in: .whitespaces)
        if text.isEmpty || times.isEmpty { continue }
        for t in times { out.append(LyricLine(time: t, text: text)) }
    }
    return out.sorted { $0.time < $1.time }
}

/// KRC 逐字解析：行头 [行起始毫秒,行持续毫秒]，字块 <偏移毫秒,时长毫秒,0>字
func parseKrc(_ raw: String) -> [LyricLine] {
    var out: [LyricLine] = []
    let headTag = try? NSRegularExpression(pattern: #"^\[(\d+),(\d+)\]"#)
    let wordTag = try? NSRegularExpression(pattern: #"^\<(\d+),(\d+),\d*\>([^<]*)"#)
    for line in raw.components(separatedBy: .newlines) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let ns = trimmed as NSString
        guard let hm = headTag?.firstMatch(in: trimmed, range: NSRange(location: 0, length: ns.length)) else { continue }
        let st = (Double(ns.substring(with: hm.range(at: 1))) ?? 0) / 1000.0
        let lineDur = (Double(ns.substring(with: hm.range(at: 2))) ?? 0) / 1000.0
        var rest = ns.substring(from: hm.range(at: 0).length)
        var chars: [LyricChar] = []
        var text = ""
        while rest.hasPrefix("<") {
            let rns = rest as NSString
            guard let wm = wordTag?.firstMatch(in: rest, range: NSRange(location: 0, length: rns.length)) else { break }
            let off = (Double(rns.substring(with: wm.range(at: 1))) ?? 0) / 1000.0
            let dur = (Double(rns.substring(with: wm.range(at: 2))) ?? 0) / 1000.0
            let wtext = rns.substring(with: wm.range(at: 3))
            if !wtext.isEmpty { chars.append(LyricChar(offset: off, duration: dur, text: wtext)) }
            text += wtext
            rest = rns.substring(from: wm.range(at: 0).length)
        }
        if text.isEmpty { continue }
        out.append(LyricLine(time: st, text: text, chars: chars,
                             duration: lineDur > 0 ? lineDur : nil))
    }
    return out.sorted { $0.time < $1.time }
}

func mmssToSec(_ tag: String) -> Double? {
    let parts = tag.split(separator: ":")
    guard parts.count == 2, let m = Double(parts[0]), let s = Double(parts[1]) else { return nil }
    return m * 60 + s
}

// MARK: - 歌词显示设置（行距 / 字号 / 高亮色 / 对齐，存本地；默认取苹果音乐观感）

final class LyricStyle: ObservableObject {
    static let shared = LyricStyle()

    /// 可选高亮色（默认白，和苹果音乐一致）
    static let palette: [(name: String, hex: UInt32)] = [
        ("白", 0xFFFFFF), ("黄", 0xFFE14D), ("青", 0x12C2A0),
        ("蓝", 0x4C9BFF), ("粉", 0xFF7BA8), ("紫", 0xB07BFF),
    ]

    @Published var lineSpacing: Double { didSet { d.set(lineSpacing, forKey: "lyricLineSpacing") } }
    @Published var fontSize: Double { didSet { d.set(fontSize, forKey: "lyricFontSize") } }
    @Published var colorIndex: Int { didSet { d.set(colorIndex, forKey: "lyricColorIndex") } }
    /// 0 左 1 中 2 右
    @Published var alignIndex: Int { didSet { d.set(alignIndex, forKey: "lyricAlignIndex") } }
    /// 字体：system 或 PostScript 名（内置字体 / 用户导入字体）
    @Published var fontID: String { didSet { d.set(fontID, forKey: "lyricFontID") } }
    /// 歌词空白段显示间奏提示
    @Published var showInterludes: Bool { didSet { d.set(showInterludes, forKey: "lyricShowInterludes") } }
    /// 拖动歌词时在左侧显示每行时间标尺
    @Published var showTimeRuler: Bool { didSet { d.set(showTimeRuler, forKey: "lyricShowTimeRuler") } }
    /// 歌词整体提前 / 延后的秒数（正的表示歌词来得更早），对不上轴的老歌用它手动对齐
    @Published var offset: Double { didSet { d.set(offset, forKey: "lyricOffset") } }

    private var d: UserDefaults { .standard }

    var highlight: Color {
        let i = min(max(colorIndex, 0), Self.palette.count - 1)
        return Color(hex: Self.palette[i].hex)
    }

    var textAlignment: TextAlignment {
        switch alignIndex {
        case 0: return .leading
        case 2: return .trailing
        default: return .center
        }
    }

    var frameAlign: Alignment {
        switch alignIndex {
        case 0: return .leading
        case 2: return .trailing
        default: return .center
        }
    }

    /// 选中的歌词字体；字体被卸载/文件损坏时回退系统字体
    func uiFont(size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        guard fontID != "system", !fontID.isEmpty,
              let base = UIFont(name: fontID, size: size) else {
            return .systemFont(ofSize: size, weight: weight)
        }
        if weight.rawValue >= UIFont.Weight.semibold.rawValue {
            let traits = base.fontDescriptor.symbolicTraits.union(.traitBold)
            if let desc = base.fontDescriptor.withSymbolicTraits(traits) {
                return UIFont(descriptor: desc, size: size)
            }
        }
        return base
    }

    func swiftFont(size: CGFloat, weight: UIFont.Weight = .regular) -> Font {
        Font(uiFont(size: size, weight: weight))
    }

    private init() {
        let u = UserDefaults.standard
        // v2：整页换成苹果音乐观感，旧版的字号/对齐/逐字偏好一次性覆盖掉
        let migrated = (u.object(forKey: "lyricStyleV2") as? Bool) ?? false
        if migrated {
            lineSpacing = u.object(forKey: "lyricLineSpacing") as? Double ?? 16
            fontSize = u.object(forKey: "lyricFontSize") as? Double ?? 26
            colorIndex = u.object(forKey: "lyricColorIndex") as? Int ?? 0
            alignIndex = u.object(forKey: "lyricAlignIndex") as? Int ?? 0
        } else {
            lineSpacing = 16
            fontSize = 26
            colorIndex = 0
            alignIndex = 0
            u.set(true, forKey: "lyricStyleV2")
            u.set(16.0, forKey: "lyricLineSpacing")
            u.set(26.0, forKey: "lyricFontSize")
            u.set(0, forKey: "lyricColorIndex")
            u.set(0, forKey: "lyricAlignIndex")
        }
        fontID = u.string(forKey: "lyricFontID") ?? "system"
        showInterludes = u.object(forKey: "lyricShowInterludes") as? Bool ?? true
        showTimeRuler = u.object(forKey: "lyricShowTimeRuler") as? Bool ?? true
        let off = u.object(forKey: "lyricOffset") as? Double ?? 0
        offset = min(max(off, -2), 2)
    }
}

/// 高频播放进度单独放一个对象：列表页只观察 Player 的「当前歌/播放状态」，
/// 不再被 0.1 秒一次的 currentTime / progress 刷新带着整页重绘。
final class PlaybackClock: ObservableObject {
    @Published var progress: Double = 0
    @Published var currentTime: Int = 0
    @Published var rawTime: Double = 0
    @Published var duration: Int = 0
}

final class Player: ObservableObject {
    static let shared = Player()

    let clock = PlaybackClock()

    @Published var current: Song?
    @Published var playing = false
    @Published var showFull = false
    @Published var loading = false
    @Published var lyric: [LyricLine] = []
    @Published var showQueue = false
    @Published var showComments = false
    @Published var showLyricSettings = false
    @Published var showRelated = false
    /// 队列是从哪儿播起来的（队列页里显示「来自：xxx」）
    @Published var sourceName = "播放队列"
    /// 0 顺序循环 1 单曲循环 2 随机
    @Published var repeatMode = 0
    /// 点「最近」时递增，队列页据此滚到当前行
    @Published var focusToken = 0
    /// 列表进入多选态时先把 mini 播放条藏起来，免得压住底部操作栏
    @Published var miniBarHidden = false
    /// 定时关闭：到点自动暂停
    @Published var sleepTimerEnd: Date?
    @Published var sleepRemaining: Int = 0
    /// 无损曲目正在等落盘再跳转（界面显示「精确定位中…」）
    @Published var preciseSeekPending = false

    // 队列和下标都要能被界面观察到（删歌 / 换曲后队列页要立刻刷新）
    @Published private var queue: [Song] = []
    @Published private var index = 0

    var progress: Double { clock.progress }
    var currentTime: Int { clock.currentTime }
    /// 精确到小数的播放秒数，用于 KRC 逐字点亮
    var rawTime: Double { clock.rawTime }
    var duration: Int { clock.duration }
    var sleepTimerText: String {
        let s = max(sleepRemaining, 0)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    /// 播放位置插值：每 0.1 秒采到新的真实时间就重新锚定，采样之间只做很短的线性外推。
    /// 这样 30Hz 的歌词/间奏动画不会因为 10Hz 时钟而一格一格跳，也不会累积漂移。
    func interpolatedTime() -> Double {
        guard playing, !seeking, av.timeControlStatus == .playing,
              let anchor = clockAnchorDate else { return clock.rawTime }
        let elapsed = Date().timeIntervalSince(anchor)
        guard elapsed >= 0, elapsed <= 1.0 else { return clock.rawTime }
        let value = clockAnchorValue + elapsed
        let total = usableDuration()
        return total > 0 ? min(value, total) : value
    }

    private func anchorClock(_ value: Double) {
        clockAnchorValue = value
        clockAnchorDate = Date()
    }

    var queueSongs: [Song] { queue }
    var currentIndex: Int { index }
    private let av = AVPlayer()
    private var timer: Timer?
    private var sleepTimer: Timer?
    /// 换歌/切音质时给网络请求留出后台时间，避免音频空档被系统挂起
    private var bgTask: UIBackgroundTaskIdentifier = .invalid
    private var endObserver: NSObjectProtocol?
    /// 换歌/切音质后预约的「就绪再定位」：不等整首下载，item 首帧就绪即补做 seek
    private var pendingSeek: Double?
    private var pendingSeekDeadline: Date?
    /// 封面缓存，锁屏信息每秒刷新时不用重复下载；用 NSCache 限制数量，避免后台被内存压力杀掉
    private let artCache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 12
        c.totalCostLimit = 24 * 1024 * 1024
        return c
    }()
    /// 队列放到尾时的续歌方式（电台/私人 FM 用），返回新歌就接着放
    var refill: ((@escaping ([Song]) -> Void) -> Void)?
    /// 云盘这类不走 /song/url 的歌：先解析好直链，下一次 load 直接用
    private var directURL: String?
    /// 正在跳转：期间不写进度/歌词，等定位完成再回写
    private var seeking = false
    private var seekToken = 0
    private var seekTimeout: DispatchWorkItem?
    /// 最近一次从 AVPlayer 采到的真实时间；两个采样点之间用 Date 插值，避免歌词/三点 0.1 秒一格地跳
    private var clockAnchorDate: Date?
    private var clockAnchorValue: Double = 0
    /// 当前这首的流地址（无损落盘用）
    private var streamURL: String?
    /// 正在为哪首做无损落盘
    private var cachingHash: String?
    /// 落盘期间又点的目标位置，落完直接跳到这里
    private var pendingAfterCache: Double?
    /// 远程 FLAC 上的拖动：先记住目标，等整首落盘、换成沙盒文件后再精确跳。
    /// 远程流 seek 只能按平均码率猜字节位，落点常差好几秒，而播放器回报的时间轴
    /// 又是「请求的那个时刻」，所以一跳完歌词就和耳朵听到的错开。
    private var pendingFlacSeek: Double?
    private var pendingFlacSeekAt: Date?
    /// 正在后台备本地 item（备好再换，避免挂着再 seek 的顿挫）
    private var adoptingLocal = false
    private var preparedItem: AVPlayerItem?
    private var refilling = false
    /// 上一次已经推给系统的歌词行，变了才刷新，省电也避开系统限流
    private var lastPushedLine = ""

    private init() {
        activateAudioSession()
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
        ) { [weak self] _ in
            self?.next(auto: true)
        }
        // 电话/其它 App 打断后恢复；同时让系统把远程控制事件交给本 App
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] n in
            guard let self = self,
                  let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            if type == .began {
                self.playing = false
            } else {
                let opt = (n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt)
                    .flatMap { AVAudioSession.InterruptionOptions(rawValue: $0) }
                self.activateAudioSession()
                if opt?.contains(.shouldResume) == true, self.current != nil {
                    self.av.play()
                    self.playing = true
                }
                self.updateNowPlaying()
            }
        }
        // 音频服务被系统重启（切换输出设备、系统音频进程重启）后重新激活，否则会静音并被挂起
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.activateAudioSession()
            self?.updateNowPlaying()
        }
        DispatchQueue.main.async { UIApplication.shared.beginReceivingRemoteControlEvents() }
        setupRemote()
    }

    private func activateAudioSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default)
        try? s.setActive(true)
    }

    /// 收到内存警告时清掉封面缓存，锁屏封面下次刷新时再拉
    func trimMemory() {
        artCache.removeAllObjects()
    }

    private func beginLoadTask() {
        endLoadTask()
        bgTask = UIApplication.shared.beginBackgroundTask(withName: "loadSong") { [weak self] in
            self?.endLoadTask()
        }
    }

    private func endLoadTask() {
        guard bgTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(bgTask)
        bgTask = .invalid
    }

    // MARK: 播放控制

    func play(_ songs: [Song], at: Int = 0, from: String = "播放队列") {
        guard !songs.isEmpty, at < songs.count else { return }
        queue = songs.map { Store.normalized($0) }
        index = at
        sourceName = from
        refill = nil
        refilling = false
        load()
    }

    /// 追加到队列末尾（队列空就直接开播）
    func enqueue(_ songs: [Song]) {
        guard !songs.isEmpty else { return }
        let add = songs.map { Store.normalized($0) }
        if queue.isEmpty {
            play(add, at: 0, from: "播放队列")
            return
        }
        queue.append(contentsOf: add)
    }

    /// 插到当前播放的下一首
    func playNext(_ songs: [Song]) {
        guard !songs.isEmpty else { return }
        let add = songs.map { Store.normalized($0) }
        if queue.isEmpty {
            play(add, at: 0, from: "播放队列")
            return
        }
        queue.insert(contentsOf: add, at: min(index + 1, queue.count))
    }

    /// 用外部直链播一首（云盘音乐 /user/cloud/url 拿到的地址）
    func playDirect(_ song: Song, url: String, from: String = "云盘") {
        directURL = url
        play([song], at: 0, from: from)
    }

    private func load() {
        let song = queue[index]
        activateAudioSession()
        // 换歌时清掉上一次跳转的挂起状态，避免新歌进度被冻住
        seeking = false
        seekToken += 1
        seekTimeout?.cancel()
        seekTimeout = nil
        streamURL = nil
        current = song
        Store.shared.addRecent(song)
        loading = true
        clock.progress = 0
        clock.currentTime = 0
        clock.rawTime = 0
        clockAnchorDate = nil
        clockAnchorValue = 0
        pendingSeek = nil
        pendingSeekDeadline = nil
        pendingFlacSeek = nil
        pendingFlacSeekAt = nil
        adoptingLocal = false
        preparedItem = nil
        preciseSeekPending = false
        clock.duration = max(song.duration, 0)
        lyric = []
        // 已下载的歌优先读沙盒里缓存的歌词，飞行模式也有词
        if let local = DL.localLyric(song.hash) {
            lyric = local.isKrc ? parseKrc(local.text) : parseLrc(local.text)
        } else {
            Api.shared.lyric(hash: song.hash, mixSongId: song.mixSongId, albumAudioId: song.albumAudioId, name: song.name, singer: song.singer, duration: song.duration) { [weak self] text, isKrc in
                guard let self = self, self.current?.hash == song.hash else { return }
                self.lyric = isKrc ? parseKrc(text) : parseLrc(text)
                if !text.isEmpty {
                    let content = isKrc ? "#krc\n" + text : text
                    let path = DL.lyricPath(hash: song.hash)
                    DispatchQueue.global(qos: .utility).async {
                        try? content.write(toFile: path, atomically: true, encoding: .utf8)
                    }
                }
                self.pushNow(force: true)
            }
        }
        let filePath = song.localFile ?? DL.path(hash: song.hash)
        if FileManager.default.fileExists(atPath: filePath) {
            loading = false
            startFile(URL(fileURLWithPath: filePath))
            return
        }
        // 无损已经落过盘：直接读本地文件，定位才准
        if losslessMode {
            let cached = DL.cachePath(hash: song.hash)
            if FileManager.default.fileExists(atPath: cached) {
                loading = false
                startFile(URL(fileURLWithPath: cached))
                return
            }
        }
        // 云盘等外部直链：不走 /song/url
        if let direct = directURL, direct.hasPrefix("http"), let u = URL(string: direct) {
            directURL = nil
            loading = false
            startFile(u)
            return
        }
        beginLoadTask()
        Api.shared.songUrl(hash: song.hash) { [weak self] url in
            guard let self = self else { return }
            self.endLoadTask()
            self.loading = false
            guard let s = url, let u = URL(string: s) else {
                self.playing = false
                return
            }
            self.streamURL = s
            self.av.replaceCurrentItem(with: self.makeItem(u))
            self.av.play()
            self.playing = true
            self.applyStoredRate()
            self.startTimer()
            self.pushNow(force: true)
            // 边听边把整首 FLAC 落到 Caches/AudioCache。归档完成后无缝换成本地文件：
            // 远程 FLAC 的 seek 落点依赖流的 seektable，经常偏几百毫秒；本地文件定位才是样本级准确的。
            if self.losslessMode, u.pathExtension.lowercased() == "flac" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                    guard let self = self,
                          self.current?.hash == song.hash,
                          self.streamURL == s else { return }
                    self.prefetchFlac(hash: song.hash, url: s, priority: 0.5)
                }
            }
        }
    }

    /// 本地文件直接播（已下载的歌，断网也能放）
    private func startFile(_ u: URL) {
        activateAudioSession()
        av.replaceCurrentItem(with: makeItem(u))
        av.play()
        playing = true
        applyStoredRate()
        startTimer()
        pushNow(force: true)
    }

    // MARK: 音质切换

    static let qualityOrder = ["auto", "128", "320", "flac"]
    static func qualityLabel(_ q: String) -> String {
        switch q {
        case "128": return "128K"
        case "320": return "320K"
        case "flac": return "无损"
        default: return "自动"
        }
    }

    /// 播放页胶囊：循环切换音质并按新音质重新拉流，尽量保留当前进度
    func cycleQuality() {
        let order = Self.qualityOrder
        let idx = order.firstIndex(of: Store.shared.quality) ?? 0
        Store.shared.quality = order[(idx + 1) % order.count]
        reloadCurrent(keepPosition: true)
    }

    /// 用当前歌曲重新拉流（切换音质等）；本地已下载文件不换源
    func reloadCurrent(keepPosition: Bool) {
        guard let song = current else { return }
        activateAudioSession()
        let pos = keepPosition ? clock.rawTime : 0
        let filePath = song.localFile ?? DL.path(hash: song.hash)
        if FileManager.default.fileExists(atPath: filePath) { return }
        beginLoadTask()
        Api.shared.songUrl(hash: song.hash) { [weak self] url in
            guard let self = self else { return }
            self.endLoadTask()
            guard self.current?.hash == song.hash else { return }
            guard let s = url, let u = URL(string: s) else {
                self.playing = false
                return
            }
            self.av.replaceCurrentItem(with: self.makeItem(u))
            self.av.play()
            self.playing = true
            self.startTimer()
            // 不抢在 item 就绪前 seek：预约到首帧就绪后再补定位，避免 FLAC 起流慢时 seek 被丢弃
            self.schedulePendingSeek(pos)
            self.pushNow(force: true)
        }
    }

    /// 预约一次「就绪再定位」：pos 为 0 表示从头播，无需 seek；超时 3s 兜底直接定位
    private func schedulePendingSeek(_ target: Double) {
        guard target > 0 else {
            pendingSeek = nil
            pendingSeekDeadline = nil
            return
        }
        pendingSeek = target
        pendingSeekDeadline = Date().addingTimeInterval(3)
    }

    func toggle() {        if av.timeControlStatus == .playing {
            av.pause()
            playing = false
        } else {
            activateAudioSession()
            av.play()
            playing = true
            applyStoredRate()
            startTimer()
        }
        pushNow(force: true)
    }

    // MARK: 定时关闭

    func setSleepTimer(minutes: Int) {
        cancelSleepTimer()
        guard minutes > 0 else { return }
        let end = Date().addingTimeInterval(Double(minutes * 60))
        sleepTimerEnd = end
        sleepRemaining = minutes * 60
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.tickSleepTimer()
        }
        RunLoop.main.add(t, forMode: .common)
        sleepTimer = t
    }

    func cancelSleepTimer() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepTimerEnd = nil
        sleepRemaining = 0
    }

    private func tickSleepTimer() {
        guard let end = sleepTimerEnd else {
            return
        }
        let left = Int(ceil(end.timeIntervalSinceNow))
        if left <= 0 {
            if av.timeControlStatus == .playing {
                av.pause()
                playing = false
                pushNow(force: true)
            }
            cancelSleepTimer()
        } else {
            sleepRemaining = left
        }
    }

    func next(auto: Bool = false) {
        guard !queue.isEmpty else { return }
        if auto && repeatMode == 1 {
            // 单曲循环：重头再放这首
            index = currentIndex
            load()
            return
        }
        // 顺序播放到队列末尾：有续歌方式就补一批，补不到再回到开头
        if auto, repeatMode == 0, index >= queue.count - 1, let more = refill, !refilling {
            refilling = true
            beginLoadTask()
            let before = queue.count
            more { [weak self] list in
                guard let self = self else { return }
                self.endLoadTask()
                self.refilling = false
                var seen = Set(self.queue.map { $0.hash })
                for s in list where !seen.contains(s.hash) {
                    self.queue.append(Store.normalized(s))
                    seen.insert(s.hash)
                }
                if self.queue.count > before {
                    self.index = min(before, self.queue.count - 1)
                } else {
                    self.index = (self.index + 1) % self.queue.count
                }
                self.load()
            }
            return
        }
        if repeatMode == 2, queue.count > 1 {
            // 随机：避开当前这首
            var i = index
            while i == index { i = Int.random(in: 0..<queue.count) }
            index = i
        } else {
            index = (index + 1) % queue.count
        }
        load()
    }

    /// 顺序 → 单曲 → 随机 循环切换
    func cycleRepeat() { repeatMode = (repeatMode + 1) % 3 }

    /// 直接切播放模式：0 顺序循环 / 1 单曲循环 / 2 随机
    func setRepeat(_ mode: Int) {
        repeatMode = min(max(mode, 0), 2)
    }

    /// 让队列页滚回正在播放的那行
    func revealCurrent() { focusToken &+= 1 }

    /// 从队列里删掉一首（删的是当前这首就顺势播下一位）
    func removeAt(_ i: Int) {
        guard i >= 0, i < queue.count else { return }
        let wasCurrent = i == index
        queue.remove(at: i)
        if queue.isEmpty {
            av.pause()
            playing = false
            current = nil
            index = 0
            return
        }
        if i < index {
            index -= 1
        } else if wasCurrent {
            index = min(index, queue.count - 1)
            load()
        } else if index >= queue.count {
            index = queue.count - 1
        }
    }

    func prev() {
        guard !queue.isEmpty else { return }
        index = (index - 1 + queue.count) % queue.count
        load()
    }

    func playAt(_ i: Int) {
        guard i >= 0, i < queue.count else { return }
        index = i
        load()
    }

    func seek(to ratio: Double) {
        guard av.currentItem != nil else { return }
        let total = usableDuration()
        guard total > 0 else { return }
        let target = total * ratio
        performSeek(target: target, ratio: ratio)
    }

    /// 快进 / 快退（秒），正数往后、负数往前
    func skip(by seconds: Double) {
        guard av.currentItem != nil else { return }
        let total = usableDuration()
        var t = clock.rawTime + seconds
        if total > 0 { t = min(max(t, 0), total) }
        performSeek(target: t, ratio: nil)
    }

    /// 播放倍速：0.5 ~ 2.0，立即作用到当前播放，换歌后沿用
    func setSpeed(_ v: Double) {
        let s = min(max(v, 0.5), 2.0)
        Store.shared.playbackSpeed = s
        if av.timeControlStatus == .playing { av.rate = Float(s) }
    }

    /// 换 item / 开播之后把存下来的倍速补上
    private func applyStoredRate() {
        let s = Store.shared.playbackSpeed
        guard s != 1 else { return }
        if playing || av.timeControlStatus == .playing { av.rate = Float(s) }
    }

    /// 点击歌词行时跳转
    func seekTo(sec: Double) {
        guard av.currentItem != nil else { return }
        let total = usableDuration()
        guard total > 0 else { return }
        let t = min(max(sec, 0), total)
        performSeek(target: t, ratio: t / total)
    }

    /// 时长：FLAC 远程流刚就绪时 item.duration 可能偏小甚至为 0，
    /// 拿它去 clamp 会把「点 2:30 的歌」截到几十秒，听起来就是进度和声音对不上
    private func usableDuration() -> Double {
        let itemD = av.currentItem?.duration.seconds ?? 0
        let known = Double(duration)
        if itemD.isFinite, itemD > 0 { return max(itemD, known) }
        return known > 0 ? known : 0
    }

    /// 统一跳转：一律零容差精确定位；跳转期间冻结进度/歌词回写，
    /// 避免 FLAC 缓冲期 currentTime 还是旧值、界面先跳回去再被拉回
    private func performSeek(target: Double, ratio: Double?) {
        guard av.currentItem != nil else { return }
        let total = usableDuration()
        var t = max(0, target)
        if total > 0 { t = min(t, total) }
        // 还在放远程 FLAC 时不要直接 seek：AVFoundation 只能按平均码率估字节位，
        // 跳完耳朵听到的位置和 currentTime 报的位置差好几秒，歌词就整段错开。
        // 这里先记下目标，等整首落盘换成本地文件再跳；等待期间音乐照常播、歌词不失步。
        if remoteFlacStream, let hash = current?.hash, let s = streamURL {
            pendingFlacSeek = t
            pendingFlacSeekAt = Date()
            preciseSeekPending = true
            prefetchFlac(hash: hash, url: s, priority: 1.0)
            return
        }
        seekNow(target: t, ratio: ratio)
    }

    private func seekNow(target: Double, ratio: Double?) {
        let total = usableDuration()
        var t = max(0, target)
        if total > 0 { t = min(t, total) }
        let time = CMTime(seconds: t, preferredTimescale: 600)

        seeking = true
        seekToken += 1
        let token = seekToken
        seekTimeout = DispatchWorkItem { [weak self] in
            guard let self = self, token == self.seekToken else { return }
            self.seeking = false
        }
        if let w = seekTimeout { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: w) }

        av.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            guard let self = self, token == self.seekToken else { return }
            DispatchQueue.main.async {
                let now = self.av.currentTime().seconds
                if finished, now.isFinite, abs(now - t) <= 0.5 {
                    self.commitSeek(now)
                    return
                }
                // 远程 FLAC 偶发落点偏差：再精确跳一次，仍不准就以播放器真实位置为准，别硬写目标值
                self.av.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] ok in
                    guard let self = self, token == self.seekToken else { return }
                    DispatchQueue.main.async {
                        let real = self.av.currentTime().seconds
                        self.commitSeek((ok && real.isFinite) ? real : t)
                    }
                }
            }
        }
    }

    /// 无损/自动音质：都可能拿到 FLAC 流，定位走本地缓存才准
    private var losslessMode: Bool {
        Store.shared.quality == "flac" || Store.shared.quality == "auto"
    }

    /// 当前是不是还在放远程 FLAC。换成沙盒文件后 streamURL 会清空，这里就是 false
    private var remoteFlacStream: Bool {
        guard let s = streamURL, let u = URL(string: s), !u.isFileURL else { return false }
        return u.pathExtension.lowercased() == "flac"
    }

    /// 本地无损用精确时间轴的 asset：AVFoundation 会读整份文件的 seektable，
    /// 拖动才能落到实处。远程流不能加这个选项，否则起播要等它把时长算完。
    private func makeItem(_ u: URL) -> AVPlayerItem {
        let item: AVPlayerItem
        if u.isFileURL, u.pathExtension.lowercased() == "flac" {
            let asset = AVURLAsset(url: u, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
            item = AVPlayerItem(asset: asset)
        } else {
            item = AVPlayerItem(url: u)
        }
        // 倍速播放时保持音高（不变成花栗鼠）
        item.audioTimePitchAlgorithm = .spectral
        return item
    }

    /// 无损流：边播边整首落盘。落完先不切——正听着歌突然换 item 会卡一下 / 跳一下；
    /// 等真要拖动时再换成本地文件（提前备好、跳到目标位置再挂上去），听歌过程全程无缝。
    private func prefetchFlac(hash: String, url: String, priority: Float) {
        let cached = DL.cachePath(hash: hash)
        if FileManager.default.fileExists(atPath: cached) {
            adoptLocalFlac(hash: hash, path: cached)
            return
        }
        if cachingHash == hash { return }
        cachingHash = hash
        DL.shared.cacheStream(url: url, hash: hash, priority: priority) { [weak self] path in
            guard let self = self else { return }
            if self.cachingHash == hash { self.cachingHash = nil }
            guard let path else {
                // 落盘失败（直链过期之类）：退回远程流上的一次近似跳转，总比按下去没反应好
                if self.current?.hash == hash, self.streamURL == url, let p = self.pendingFlacSeek {
                    self.pendingFlacSeek = nil
                    self.pendingFlacSeekAt = nil
                    self.preciseSeekPending = false
                    self.seekNow(target: p, ratio: nil)
                }
                return
            }
            guard self.streamURL == url else { return }
            // 没人等着跳转就只留文件、不换 item：换 item 本身就会打断正在播的声音
            if self.pendingFlacSeek != nil {
                self.adoptLocalFlac(hash: hash, path: path)
            }
        }
    }

    /// 把当前播放无感切到落好盘的 FLAC 上。
    /// 先在后台把本地 item 备好（等它就绪并跳到目标位置），再一次性挂到播放器上——
    /// 挂上之后再 seek 会先出一段旧位置的声音，听起来就是「切本地时卡一下」。
    private func adoptLocalFlac(hash: String, path: String) {
        guard current?.hash == hash, streamURL != nil else { return }
        guard !adoptingLocal else { return }
        guard FileManager.default.fileExists(atPath: path) else { return }
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        guard bytes > 1_000_000 else { return }
        adoptingLocal = true
        let live = av.currentTime().seconds
        let wanted = pendingFlacSeek ?? (live.isFinite ? live : clock.rawTime)
        let total = usableDuration()
        let position = max(0, total > 0 ? min(wanted, total) : wanted)
        let startedAt = Date()
        prepareLocalItem(URL(fileURLWithPath: path), at: position) { [weak self] item in
            guard let self = self else { return }
            self.adoptingLocal = false
            guard self.current?.hash == hash, self.streamURL != nil else { return }
            let wasPlaying = self.playing || self.av.timeControlStatus == .playing
            // 预定位到挂上之间歌还在往前走，这段时长要补回去，接缝才听不出来
            let drift = wasPlaying ? Date().timeIntervalSince(startedAt) : 0
            var landed = self.pendingFlacSeek ?? (position + drift)
            let totalNow = self.usableDuration()
            if totalNow > 0 { landed = min(max(landed, 0), totalNow) }
            self.preparedItem = nil
            self.av.replaceCurrentItem(with: item)
            self.streamURL = nil
            if wasPlaying { self.av.play() }
            self.playing = wasPlaying
            self.applyStoredRate()
            self.startTimer()
            self.pendingFlacSeek = nil
            self.pendingFlacSeekAt = nil
            self.preciseSeekPending = false
            self.commitSeek(landed)
            self.pushNow(force: true)
            // 兜底核对：换的途中又拖了、预定位没生效、或这期间歌往前走了一段，
            // 只要本地文件报的位置和目标差得多，就在本地文件上补一次精确定位
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                guard let self = self, self.streamURL == nil, self.current?.hash == hash else { return }
                let now = self.av.currentTime().seconds
                guard !now.isFinite || abs(now - landed) > 0.35 else { return }
                self.av.seek(to: CMTime(seconds: landed, preferredTimescale: 600),
                             toleranceBefore: .zero, toleranceAfter: .zero) { _ in }
            }
        }
    }

    /// 离线备好一个本地 item：等它就绪，并先跳到目标位置，之后挂上播放器即可直接出声。
    private func prepareLocalItem(_ u: URL, at position: Double, done: @escaping (AVPlayerItem) -> Void) {
        let item = makeItem(u)
        preparedItem = item
        var tries = 0
        func attempt() {
            let ready = item.status == .readyToPlay
            if !ready && item.status != .failed && tries < 40 {
                tries += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: attempt)
                return
            }
            guard ready, position > 0 else {
                done(item)
                return
            }
            item.seek(to: CMTime(seconds: position, preferredTimescale: 600),
                      toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                DispatchQueue.main.async { done(item) }
            }
        }
        attempt()
    }

    private func commitSeek(_ now: Double) {
        seeking = false
        seekTimeout?.cancel()
        seekTimeout = nil
        let total = usableDuration()
        if total > 0 {
            clock.progress = min(max(now / total, 0), 1)
        }
        clock.rawTime = now
        clock.currentTime = Int(now)
        anchorClock(now)
    }

    private func startTimer() {
        timer?.invalidate()
        // 挂 common 模式：拖动 UIScrollView 时 RunLoop 切到跟踪模式，默认模式的 Timer 会被冻结
        // 0.1s 高频同步：逐字高亮平滑、seek 后歌词快速回位
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let item = self.av.currentItem else { return }
            // 就绪再定位：item 首帧就绪（或超时兜底）后补做跳转，避免起流慢时 seek 被丢弃
            if let pending = self.pendingSeek {
                let ready = item.status == .readyToPlay
                let timedOut = Date() > (self.pendingSeekDeadline ?? Date())
                if ready {
                    self.pendingSeek = nil
                    self.pendingSeekDeadline = nil
                    self.performSeek(target: pending, ratio: nil)
                } else if timedOut {
                    // 一直没就绪就放弃这次预约：对着没就绪的 item 硬跳只会跳丢
                    self.pendingSeek = nil
                    self.pendingSeekDeadline = nil
                }
            }
            if self.seeking { return }
            // 等落盘的拖动别一直挂着：超过 20 秒还没落完就丢掉，免得几分钟后突然跳走
            if let at = self.pendingFlacSeekAt, Date().timeIntervalSince(at) > 20 {
                self.pendingFlacSeek = nil
                self.pendingFlacSeekAt = nil
                self.preciseSeekPending = false
            }
            let total = self.usableDuration()
            let now = self.av.currentTime().seconds
            guard total > 0, now.isFinite else { return }
            self.clock.progress = min(max(now / total, 0), 1)
            self.clock.currentTime = Int(now)
            self.clock.rawTime = now
            self.anchorClock(now)
            self.clock.duration = Int(max(total, Double(self.current?.duration ?? 0)))
            let isPlaying = self.av.timeControlStatus == .playing
            if isPlaying != self.playing {
                self.playing = isPlaying
                self.pushNow(force: true)
            } else {
                self.pushNow()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // MARK: 锁屏 / 控制中心

    private func setupRemote() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            self?.av.play()
            self?.playing = true
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            self?.av.pause()
            self?.playing = false
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in
            self?.next()
            return .success
        }
        c.previousTrackCommand.addTarget { [weak self] _ in
            self?.prev()
            return .success
        }
        c.changePlaybackPositionCommand.addTarget { [weak self] e in
            guard let self = self,
                  let event = e as? MPChangePlaybackPositionCommandEvent,
                  let item = self.av.currentItem else { return .commandFailed }
            self.av.seek(to: CMTime(seconds: event.positionTime, preferredTimescale: 600))
            return .success
        }
    }

    private func updateNowPlaying() {
        guard let s = current else { return }
        let line = lyricLine()
        let show = playing && !line.isEmpty
        var info: [String: Any] = [
            // 锁屏 / 控制中心同样把「标题位」让给歌词，播完一句就换一句
            MPMediaItemPropertyTitle: show ? line : s.name,
            MPMediaItemPropertyArtist: show ? "\(s.name) · \(s.singer)" : s.singer,
            MPMediaItemPropertyAlbumTitle: s.album.isEmpty ? "青岑音乐" : s.album,
            MPMediaItemPropertyPlaybackDuration: Double(duration),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(currentTime),
            MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false,
            // 系统靠这几个字段确认「正在播放的是哪个 App 的哪条内容」，
            // 缺了它，点锁屏 / 灵动岛卡片时可能唤不起本 App
            MPNowPlayingInfoPropertyExternalContentIdentifier: "kuge:\(s.hash)",
        ]
        if #available(iOS 13.0, *) {
            MPNowPlayingInfoCenter.default().playbackState = playing ? .playing : .paused
        }
        if let img = artCache.object(forKey: s.hash as NSString) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
            MPNowPlayingInfoCenter.default().nowPlayingInfo = info
            return
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        loadArtwork(s) { [weak self] img in
            guard let self = self, let img = img, self.current?.hash == s.hash else { return }
            self.artCache.setObject(img, forKey: s.hash as NSString, cost: Int(img.size.width * img.size.height * 4))
            self.updateNowPlaying()
        }
    }

    private func loadArtwork(_ s: Song, done: @escaping (UIImage?) -> Void) {
        if s.cover.hasPrefix("/") {
            done(UIImage(contentsOfFile: s.cover))
            return
        }
        let big = coverBig(s.cover, size: "500")
        guard big.hasPrefix("http"), let u = URL(string: big) else {
            done(nil)
            return
        }
        URLSession.shared.dataTask(with: u) { data, _, _ in
            let img = data.flatMap { UIImage(data: $0) }
            DispatchQueue.main.async { done(img) }
        }.resume()
    }

    // MARK: 实时歌词（锁屏原生播放器 / 灵动岛 / 桌面组件）

    /// 此刻应该显示的那一句，没有歌词返回空串
    func lyricLine() -> String {
        guard !lyric.isEmpty else { return "" }
        let t = Double(currentTime) + 0.15
        var hit = ""
        for l in lyric {
            if l.time <= t { hit = l.text } else { break }
        }
        return hit.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 歌词行 / 播放状态变了就刷一次系统锁屏 / 控制中心
    private func pushNow(force: Bool = false) {
        let line = lyricLine()
        if !force && line == lastPushedLine { return }
        lastPushedLine = line
        updateNowPlaying()
    }

    /// 回到前台 / 被锁屏卡片拉起时，重新接管音频会话并把锁屏信息刷一遍
    func awaken() {
        activateAudioSession()
        tickSleepTimer()
        guard current != nil else { return }
        lastPushedLine = ""
        updateNowPlaying()
    }
}

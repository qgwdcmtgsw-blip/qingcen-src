import Foundation
import Nuke

struct CacheStats: Equatable {
    var lyricBytes: Int64 = 0
    var lyricCount: Int = 0
    var songBytes: Int64 = 0
    var songCount: Int = 0
    var coverBytes: Int64 = 0
    var coverCount: Int = 0
    var apiBytes: Int64 = 0
    var apiCount: Int = 0

    var totalBytes: Int64 { lyricBytes + songBytes + coverBytes + apiBytes }
}

enum CacheKind: String, CaseIterable, Identifiable, Equatable {
    case lyrics, songs, covers, api

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lyrics: return "歌词缓存"
        case .songs: return "歌曲缓存"
        case .covers: return "封面缓存"
        case .api: return "接口数据"
        }
    }

    var note: String {
        switch self {
        case .lyrics: return "已下载和播放过的 .lrc 歌词"
        case .songs: return "边听边缓存的音频，不会删除已下载歌曲"
        case .covers: return "列表、播放页和离线下载的封面图"
        case .api: return "首页、榜单、搜索等接口返回的数据"
        }
    }
}

/// 歌词 / 歌曲 / 封面 / 接口数据的统计与清理。
/// 所有磁盘遍历放到 utility 队列，设置页打开时不会阻塞主线程。
final class CacheManager {
    static let shared = CacheManager()

    private let fm = FileManager.default

    private var downloads: URL { DL.folder() }
    private var audioCache: URL {
        URL(fileURLWithPath: DL.cachePath(hash: "__cache_probe__")).deletingLastPathComponent()
    }
    private var apiCache: URL {
        let base = fm.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("api-cache", isDirectory: true)
    }

    func scan(_ done: @escaping (CacheStats) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let stats = self.measure()
            DispatchQueue.main.async { done(stats) }
        }
    }

    func clear(_ kind: CacheKind, _ done: @escaping (CacheStats) -> Void) {
        clear([kind], done)
    }

    func clearAll(_ done: @escaping (CacheStats) -> Void) {
        clear(CacheKind.allCases, done)
    }

    private func clear(_ kinds: [CacheKind], _ done: @escaping (CacheStats) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            if kinds.contains(.lyrics) {
                self.removeFiles(in: self.downloads, ext: ["lrc"])
            }
            if kinds.contains(.songs) {
                self.removeFiles(in: self.audioCache, ext: ["flac", "mp3", "m4a", "aac", "wav"])
            }
            if kinds.contains(.covers) {
                self.removeFiles(in: self.downloads, ext: ["jpg", "jpeg", "png"])
                DispatchQueue.main.async {
                    ImageCache.shared.removeAll()
                    Player.shared.trimMemory()
                    URLCache.shared.removeAllCachedResponses()
                }
            }
            if kinds.contains(.api) {
                ResponseCache.shared.clear()
                DispatchQueue.main.async {
                    URLCache.shared.removeAllCachedResponses()
                }
            }
            let stats = self.measure()
            DispatchQueue.main.async { done(stats) }
        }
    }

    private func measure() -> CacheStats {
        var s = CacheStats()
        let lyricFiles = files(in: downloads, ext: ["lrc"])
        s.lyricBytes = lyricFiles.reduce(0) { $0 + $1.1 }
        s.lyricCount = lyricFiles.count
        let songFiles = files(in: audioCache, ext: ["flac", "mp3", "m4a", "aac", "wav"])
        s.songBytes = songFiles.reduce(0) { $0 + $1.1 }
        s.songCount = songFiles.count
        let coverFiles = files(in: downloads, ext: ["jpg", "jpeg", "png"])
        s.coverBytes = coverFiles.reduce(0) { $0 + $1.1 }
        s.coverCount = coverFiles.count
        let apiFiles = files(in: apiCache, ext: nil)
        s.apiBytes = apiFiles.reduce(0) { $0 + $1.1 }
        s.apiCount = apiFiles.count
        return s
    }

    /// 只删除指定扩展名，避免清歌词时把已下载 mp3 一起删掉
    private func removeFiles(in dir: URL, ext: Set<String>?) {
        for (url, _) in files(in: dir, ext: ext) {
            try? fm.removeItem(at: url)
        }
    }

    private func files(in dir: URL, ext: Set<String>?) -> [(URL, Int64)] {
        guard fm.fileExists(atPath: dir.path),
              let e = fm.enumerator(at: dir,
                                    includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]) else {
            return []
        }
        var out: [(URL, Int64)] = []
        for case let url as URL in e {
            guard let v = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  v.isRegularFile == true else { continue }
            if let ext = ext, !ext.contains(url.pathExtension.lowercased()) { continue }
            out.append((url, Int64(v.fileSize ?? 0)))
        }
        return out
    }
}

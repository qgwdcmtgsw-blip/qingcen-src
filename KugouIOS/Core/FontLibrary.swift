import Foundation
import UIKit
import CoreText

struct LyricFontOption: Identifiable, Hashable {
    let id: String
    let title: String
    let custom: Bool
}

/// 歌词字体：内置字体 + 用户从「文件」导入并注册到当前进程的 ttf/otf。
final class FontLibrary {
    static let shared = FontLibrary()

    private let fm = FileManager.default
    private(set) var options: [LyricFontOption] = []

    private var documents: URL {
        let base = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base
    }

    private var folder: URL {
        let d = documents.appendingPathComponent("Fonts", isDirectory: true)
        if !fm.fileExists(atPath: d.path) {
            try? fm.createDirectory(at: d, withIntermediateDirectories: true)
        }
        return d
    }

    private init() {
        registerAll()
        options = loadOptions()
    }

    @discardableResult
    func reload() -> [LyricFontOption] {
        options = loadOptions()
        return options
    }

    func registerAll() {
        adoptLooseFonts()
        for url in customFiles() {
            _ = register(url)
        }
    }

    func importFont(from source: URL) throws -> LyricFontOption {
        guard ["ttf", "otf", "ttc"].contains(source.pathExtension.lowercased()) else {
            throw NSError(domain: "FontLibrary", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "只支持 ttf / otf / ttc 字体文件"])
        }
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }

        let name = source.lastPathComponent
        let dest = folder.appendingPathComponent(name)
        if fm.fileExists(atPath: dest.path) {
            try? fm.removeItem(at: dest)
        }
        try fm.copyItem(at: source, to: dest)
        guard let option = register(dest) else {
            throw NSError(domain: "FontLibrary", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "这个字体文件无法注册，换一个 ttf/otf 试试"])
        }
        options = loadOptions()
        return option
    }

    private func customFiles() -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let list = try? fm.contentsOfDirectory(at: folder,
                                                     includingPropertiesForKeys: keys) else {
            return []
        }
        return list.filter {
            ["ttf", "otf", "ttc"].contains($0.pathExtension.lowercased())
        }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// 通过 Finder / 文件 App 直接拖进应用 Documents 的字体也自动收进 Fonts 目录
    private func adoptLooseFonts() {
        guard let list = try? fm.contentsOfDirectory(at: documents,
                                                     includingPropertiesForKeys: [.isRegularFileKey]) else {
            return
        }
        for url in list where ["ttf", "otf", "ttc"].contains(url.pathExtension.lowercased()) {
            let dest = folder.appendingPathComponent(url.lastPathComponent)
            if fm.fileExists(atPath: dest.path) { try? fm.removeItem(at: dest) }
            try? fm.moveItem(at: url, to: dest)
        }
    }

    private func loadOptions() -> [LyricFontOption] {
        var out: [LyricFontOption] = [LyricFontOption(id: "system", title: "系统", custom: false)]

        let builtins: [(String, String)] = [
            ("PingFangSC-Regular", "苹方"),
            ("SongtiSC-Regular", "宋体"),
            ("KaitiSC-Regular", "楷体"),
            ("YuantiSC-Regular", "圆体"),
            ("HeitiSC-Light", "黑体"),
        ]
        var seen = Set<String>(["system"])
        for (id, title) in builtins where UIFont(name: id, size: 12) != nil {
            if seen.insert(id).inserted {
                out.append(LyricFontOption(id: id, title: title, custom: false))
            }
        }

        for url in customFiles() {
            guard let option = register(url), seen.insert(option.id).inserted else { continue }
            out.append(option)
        }
        return out
    }

    /// 注册并返回 PostScript 名；同一文件重复注册失败也算已注册，继续读描述符。
    private func register(_ url: URL) -> LyricFontOption? {
        var error: Unmanaged<CFError>?
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)

        guard let array = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let desc = array.first else { return nil }

        let ps = (CTFontDescriptorCopyAttribute(desc, kCTFontNameAttribute) as? String) ?? ""
        guard !ps.isEmpty, UIFont(name: ps, size: 12) != nil else { return nil }
        let display = (CTFontDescriptorCopyAttribute(desc, kCTFontDisplayNameAttribute) as? String)
            ?? url.deletingPathExtension().lastPathComponent
        return LyricFontOption(id: ps, title: display, custom: true)
    }
}

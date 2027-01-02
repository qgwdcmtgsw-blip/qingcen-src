import SwiftUI
import NukeUI
import UIKit

/// 评论目标：歌单（/comment/playlist）或歌曲（/comment/music）
enum CommentTarget {
    case playlist(String)
    case music(String)

    var key: String {
        switch self {
        case .playlist(let id): return "pl-" + id
        case .music(let id): return "mu-" + id
        }
    }
}

/// 评论页：全屏、分类（有图）/ 热词 / 全部 / 最热 / 最新、图片评论与图片预览、地区、等级、表情
struct CommentsView: View {
    let target: CommentTarget
    var onClose: (() -> Void)? = nil
    var light: Bool? = nil
    var bottomInset: CGFloat = 0

    @State private var items: [CommentItem] = []
    @State private var count = 0
    @State private var page = 1
    @State private var loading = false
    @State private var end = false
    @State private var loaded = false
    @State private var replies: [String: [CommentItem]] = [:]
    @State private var repliesFailed: Set<String> = []
    @State private var openTid = ""
    @State private var loadingTid = ""

    /// 0 推荐 / 1 最热 / 2 最新
    @State private var sort = 0
    @State private var onlyImage = false
    /// 服务端分类（有图等）
    @State private var classes: [CommentClassify] = []
    /// 热词
    @State private var words: [CommentHotword] = []
    /// 当前数据源：全部 / 分类 / 热词
    @State private var typeId = 0
    @State private var hotWord = ""

    /// 图片预览
    @State private var previewList: [String] = []
    @State private var previewIndex = 0
    @State private var showPreview = false

    // MARK: 配色

    /// 从深色播放页推出来时环境是强制深色，所以这里自己算一次亮 / 暗
    private var isLight: Bool { light ?? AppTheme.isLight }

    private var bg: Color {
        isLight ? Color(hex: 0xF7F8FA) : Color(hex: 0x0E1013)
    }
    private var txt: Color {
        isLight ? Color(hex: 0x121620) : Color(hex: 0xF2F4F8)
    }
    private var dim: Color {
        isLight ? Color(hex: 0x4B5566) : Color(hex: 0xB4BDCC)
    }
    private var sub: Color {
        isLight ? Color(hex: 0x8A93A6) : Color(hex: 0x7C8798)
    }
    private var fill: Color {
        isLight ? Color(hex: 0xEFF2F6) : Color(hex: 0x232932)
    }
    private var line: Color {
        isLight ? Color(hex: 0xEDF0F4) : Color(hex: 0x222833)
    }

    private var shown: [CommentItem] {
        var list = items
        if onlyImage && typeId == 0 { list = list.filter { !$0.images.isEmpty } }
        if sort == 1 { list.sort { likeValue($0.likes) > likeValue($1.likes) } }
        if sort == 2 { list.sort { $0.time > $1.time } }
        return list
    }

    private func likeValue(_ s: String) -> Double {
        if s.isEmpty { return 0 }
        if s.hasSuffix("万") { return (Double(s.dropLast()) ?? 0) * 10000 }
        let digits = s.filter { $0.isNumber || $0 == "." }
        return Double(digits) ?? 0
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            classifyRow
            if !words.isEmpty { hotwordRow }
            sortBar
            Divider().background(line)
            if items.isEmpty {
                Hint(text: loading ? "加载中…" : "还没有人评论")
                Spacer(minLength: 0)
            } else {
                listBody
            }
            inputBar
        }
        .background(bg.ignoresSafeArea())
        .preferredColorScheme(isLight ? .light : .dark)
        .onAppear { if !loaded { load(reset: true) } }
        .fullScreenCover(isPresented: $showPreview) {
            ImagePreview(list: previewList, index: $previewIndex)
        }
    }

    private var listBody: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(shown) { c in
                    VStack(spacing: 0) {
                        row(c)
                        if !c.tid.isEmpty, openTid == c.tid { repliesBlock(c) }
                        Divider().background(line.opacity(0.7)).padding(.leading, 62)
                    }
                }
                if !end {
                    Button {
                        page += 1
                        load(reset: false)
                    } label: {
                        Text(loading ? "加载中…" : "加载更多评论")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(T.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 20)
        }
    }

    // MARK: 顶部

    private var header: some View {
        HStack(spacing: 8) {
            Text("评论").font(.system(size: 19, weight: .heavy)).foregroundColor(txt)
            if count > 0 {
                Text(numText(count)).font(.system(size: 12, weight: .semibold)).foregroundColor(sub)
            }
            Spacer()
            if let close = onClose {
                Button { close() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(dim)
                        .frame(width: 30, height: 30)
                        .background(fill, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    /// 全部 + 服务端分类（有图 177 …）
    private var classifyRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("全部", on: typeId == 0 && hotWord.isEmpty) {
                    hotWord = ""
                    select(type: 0)
                }
                ForEach(classes) { c in
                    chip(c.count > 0 ? "\(c.label) \(c.count)" : c.label,
                         on: typeId == c.id && hotWord.isEmpty) {
                        hotWord = ""
                        select(type: c.id)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 8)
    }

    /// 热词：点一个只看和它相关的评论
    private var hotwordRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("热词")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(sub)
                ForEach(words.prefix(14)) { w in
                    chip("\(w.word) \(w.count)", on: hotWord == w.word) {
                        typeId = 0
                        if hotWord == w.word {
                            hotWord = ""
                            select(type: 0)
                        } else {
                            hotWord = w.word
                            select(type: 0, word: w.word)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 8)
    }

    private func chip(_ title: String, on: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(title)
                .font(.system(size: 12.5, weight: on ? .semibold : .regular))
                .foregroundColor(on ? T.accent : dim)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(on ? T.accentSoft : fill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var sortBar: some View {
        HStack(spacing: 22) {
            ForEach(Array(["推荐", "最热", "最新"].enumerated()), id: \.offset) { i, t in
                Button { sort = i } label: {
                    VStack(spacing: 5) {
                        Text(t)
                            .font(.system(size: 13, weight: sort == i ? .bold : .regular))
                            .foregroundColor(sort == i ? txt : sub)
                        Capsule()
                            .fill(sort == i ? T.accent : Color.clear)
                            .frame(width: 16, height: 2.5)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Text("共 \(numText(count)) 条").font(.system(size: 11)).foregroundColor(sub)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    // MARK: 单条评论

    private func row(_ c: CommentItem) -> some View {
        HStack(alignment: .top, spacing: 10) {
            KCover(url: c.avatar, size: 36, radius: 18)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(c.user.isEmpty ? "酷狗用户" : c.user)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(dim)
                        .lineLimit(1)
                    if !c.level.isEmpty {
                        Text(c.level)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .frame(height: 15)
                            .background(T.accent, in: Capsule())
                    }
                    Spacer(minLength: 0)
                }

                commentText(c.content, size: 15)

                if !c.images.isEmpty { images(c.images) }

                HStack(spacing: 8) {
                    Text(shortTime(c.time)).font(.system(size: 11)).foregroundColor(sub)
                    if !c.region.isEmpty {
                        Text(c.region)
                            .font(.system(size: 10))
                            .foregroundColor(sub)
                            .padding(.horizontal, 6)
                            .frame(height: 17)
                            .background(fill, in: Capsule())
                    }
                    if c.replies > 0 {
                        Button { toggleFloor(c) } label: {
                            Text(openTid == c.tid ? "收起回复" : "查看 \(c.replies) 条回复")
                                .font(.system(size: 11))
                                .foregroundColor(T.accent)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
            }

            VStack(spacing: 3) {
                Image(systemName: "hand.thumbsup")
                    .font(.system(size: 14))
                    .foregroundColor(sub)
                Text(c.likes.isEmpty ? "赞" : c.likes)
                    .font(.system(size: 10))
                    .foregroundColor(sub)
            }
            .frame(width: 34)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                UIPasteboard.general.string = copyText(c.content)
            } label: {
                Label("复制评论", systemImage: "doc.on.doc")
            }
        }
    }

    /// 图片评论：一张大图，多张 3 列；点开全屏预览
    @ViewBuilder
    private func images(_ list: [String]) -> some View {
        if list.count == 1 {
            Button {
                preview(list, at: 0)
            } label: {
                imageView(list[0], w: 210, h: 150)
            }
            .buttonStyle(.plain)
        } else {
            let cols = [GridItem(.adaptive(minimum: 84), spacing: 6)]
            LazyVGrid(columns: cols, alignment: .leading, spacing: 6) {
                ForEach(Array(list.prefix(6).enumerated()), id: \.offset) { i, u in
                    Button {
                        preview(list, at: i)
                    } label: {
                        imageView(u, w: 84, h: 84)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func preview(_ list: [String], at i: Int) {
        previewList = list
        previewIndex = i
        showPreview = true
    }

    private func imageView(_ u: String, w: CGFloat, h: CGFloat) -> some View {
        Group {
            if let url = URL(string: u), u.hasPrefix("http") {
                LazyImage(url: url) { state in
                    if let img = state.image {
                        img.resizable().scaledToFill()
                    } else {
                        Rectangle().fill(fill)
                    }
                }
            } else {
                Rectangle().fill(fill)
            }
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .clipped()
    }

    private func shortTime(_ s: String) -> String { String(s.prefix(10)) }

    // MARK: 楼层

    private func toggleFloor(_ c: CommentItem) {
        if openTid == c.tid {
            openTid = ""
            return
        }
        openTid = c.tid
        if replies[c.tid] != nil { return }
        loadingTid = c.tid
        Api.shared.floorComments(thread: c.thread, tid: c.tid, resource: resourceType) { list, ok in
            replies[c.tid] = list
            if !ok { repliesFailed.insert(c.tid) }
            loadingTid = ""
        }
    }

    /// 楼层接口要按资源类型取不同的 code：歌单、歌曲
    private var resourceType: String {
        switch target {
        case .playlist: return "playlist"
        case .music: return "music"
        }
    }

    @ViewBuilder
    private func repliesBlock(_ c: CommentItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if loadingTid == c.tid, (replies[c.tid] ?? []).isEmpty {
                Text("加载回复…").font(.system(size: 11)).foregroundColor(sub)
            } else if repliesFailed.contains(c.tid) {
                Text("回复暂时读不到，稍后再试").font(.system(size: 11)).foregroundColor(sub)
            } else if let list = replies[c.tid], list.isEmpty {
                Text("这条评论还没有回复").font(.system(size: 11)).foregroundColor(sub)
            } else if let list = replies[c.tid] {
                ForEach(list) { r in replyRow(r) }
            }
        }
        .padding(.leading, 46)
        .padding(.trailing, 16)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func replyRow(_ r: CommentItem) -> some View {
        HStack(alignment: .top, spacing: 8) {
            KCover(url: r.avatar, size: 26, radius: 13)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(r.user.isEmpty ? "酷狗用户" : r.user)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(dim)
                        .lineLimit(1)
                    if !r.level.isEmpty {
                        Text(r.level)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(T.accent)
                            .padding(.horizontal, 4)
                            .frame(height: 13)
                            .background(T.accentSoft, in: Capsule())
                    }
                    Spacer(minLength: 0)
                }
                commentText(r.content, size: 14)
                if !r.images.isEmpty { images(r.images) }
                HStack(spacing: 8) {
                    Text(shortTime(r.time)).font(.system(size: 10)).foregroundColor(sub)
                    if !r.region.isEmpty { Text(r.region).font(.system(size: 10)).foregroundColor(sub) }
                    Spacer(minLength: 0)
                }
            }
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                UIPasteboard.general.string = copyText(r.content)
            } label: {
                Label("复制评论", systemImage: "doc.on.doc")
            }
        }
    }

    // MARK: 楼中楼 //@ 引用 & 复制

    /// 酷狗楼中楼格式：「正文//@被回复人:被引用的原评论…」，拆成被回复人 + 自己的正文
    private func splitQuote(_ raw: String) -> (to: String?, body: String) {
        guard let r = raw.range(of: "//@") else { return (nil, raw) }
        let body = String(raw[..<r.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        let tail = String(raw[r.upperBound...])
        guard let ci = tail.firstIndex(where: { $0 == ":" || $0 == "：" }) else { return (nil, raw) }
        let name = String(tail[..<ci]).trimmingCharacters(in: .whitespaces)
        if name.isEmpty || name.count > 30 { return (nil, raw) }
        return (name, body)
    }

    /// 评论正文：有 //@ 引用时排成官方那种「回复 某某：正文」，名字用主题色，引用原文不再堆在正文里
    @ViewBuilder
    private func commentText(_ raw: String, size: CGFloat) -> some View {
        let p = splitQuote(raw)
        if let to = p.to, !p.body.isEmpty {
            (Text("回复 ").font(.system(size: size)).foregroundColor(sub)
             + Text(to).font(.system(size: size, weight: .medium)).foregroundColor(T.accent)
             + Text("：" + KEmoji.render(p.body)).font(.system(size: size)).foregroundColor(txt))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(KEmoji.render(raw))
                .font(.system(size: size))
                .foregroundColor(txt)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 长按复制出去的纯文本（和屏幕上看到的一致）
    private func copyText(_ raw: String) -> String {
        let p = splitQuote(raw)
        if let to = p.to, !p.body.isEmpty { return "回复 \(to)：\(p.body)" }
        return raw
    }

    // MARK: 底部输入条

    private var inputBar: some View {
        HStack(spacing: 10) {
            KCover(url: "", size: 30, radius: 15)
            HStack(spacing: 8) {
                Text("这首歌让你想到什么…")
                    .font(.system(size: 13))
                    .foregroundColor(sub)
                Spacer(minLength: 0)
                Image(systemName: "face.smiling").font(.system(size: 15)).foregroundColor(sub)
                Image(systemName: "mic").font(.system(size: 14)).foregroundColor(sub)
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(fill, in: Capsule())
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8 + bottomInset)
        .background(bg)
        .overlay(Divider().background(line), alignment: .top)
    }

    // MARK: 数据

    private func select(type: Int, word: String = "") {
        typeId = type
        hotWord = word
        sort = 0
        page = 1
        end = false
        items = []
        openTid = ""
        load(reset: true)
    }

    private func load(reset: Bool) {
        guard !loading else { return }
        if reset { pagesReset() }
        loading = true
        loaded = true

        let done: (Int, [CommentItem]) -> Void = { total, list in
            loading = false
            if total > 0 { count = total }
            if list.isEmpty { end = true }
            var seen = Set(items.map { $0.id })
            for c in list { if seen.insert(c.id).inserted { items.append(c) } }
        }

        switch target {
        case .playlist(let id):
            Api.shared.playlistComments(id: id, page: page, size: 20, done)
        case .music(let id):
            if !hotWord.isEmpty {
                Api.shared.musicHotwordComments(albumAudioId: id, hotWord: hotWord, page: page, done)
            } else if typeId > 0 {
                Api.shared.musicClassifyComments(albumAudioId: id, typeId: typeId, page: page, done)
            } else {
                Api.shared.musicComments(albumAudioId: id, page: page) { total, list, cls, wds in
                    if !cls.isEmpty { classes = cls }
                    if !wds.isEmpty { words = wds }
                    done(total, list)
                }
            }
        }
    }

    private func pagesReset() {
        // 换数据源时把分页状态清干净，避免旧 list 的 end/seen 干扰
        if page != 1 { page = 1 }
    }
}

// MARK: - 图片预览（全屏、左右翻、双指缩放、点空白关闭）

struct ImagePreview: View {
    let list: [String]
    @Binding var index: Int
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            TabView(selection: $index) {
                ForEach(Array(list.enumerated()), id: \.offset) { i, u in
                    Group {
                        if let url = URL(string: u) {
                            LazyImage(url: url) { state in
                                if let img = state.image {
                                    img.resizable().scaledToFit()
                                } else {
                                    ProgressView().tint(.white)
                                }
                            }
                        }
                    }
                    .scaleEffect(i == index ? scale : 1)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { v in scale = min(max(lastScale * v, 1), 4) }
                            .onEnded { _ in lastScale = scale }
                    )
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.16), in: Circle())
                }
                .buttonStyle(.plain)
                Spacer()
                if list.count > 1 {
                    Text("\(index + 1) / \(list.count)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Color.white.opacity(0.16), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
        }
        .onChange(of: index) { _ in
            scale = 1
            lastScale = 1
        }
        .statusBarHidden(true)
    }
}

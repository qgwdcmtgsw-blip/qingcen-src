import SwiftUI
import NukeUI
import UIKit

private struct RankGroup: Identifiable {
    let id: Int
    let name: String
}

struct RankView: View {
    @State private var cards: [RankCard] = []
    @State private var loading = false

    /// 后端的 classify 1..5，对应下面五组
    private let groups: [RankGroup] = [
        RankGroup(id: 1, name: "官方榜"),
        RankGroup(id: 2, name: "地区榜"),
        RankGroup(id: 3, name: "特色榜"),
        RankGroup(id: 4, name: "国际榜"),
        RankGroup(id: 5, name: "曲风榜")
    ]

    private let cols = [GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    PageHeader(title: "排行榜")
                        .padding(.top, 2)

                    if cards.isEmpty {
                        Hint(text: loading ? "加载中…" : "榜单没拉到，下拉再试")
                    }

                    ForEach(groups) { g in
                        let list = cards.filter { $0.group == "\(g.id)" }
                        if !list.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                // 第一组（官方榜）在顶部直接铺卡片，和客户端一致不重复写组名
                                if g.id != 1 {
                                    Text(g.name)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(T.text)
                                        .padding(.horizontal, 16)
                                }

                                if g.id == 1 {
                                    // 带前三首的详细卡：单列
                                    VStack(spacing: 12) {
                                        ForEach(list) { c in
                                            NavigationLink(destination: RankDetailView(rankid: c.id, cid: "", title: c.name)) {
                                                rankCard(c)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                } else {
                                    // 只给封面和名次概览：三列方块
                                    LazyVGrid(columns: cols, spacing: 10) {
                                        ForEach(Array(list.enumerated()), id: \.element.id) { i, c in
                                            NavigationLink(destination: RankDetailView(rankid: c.id, cid: "", title: c.name)) {
                                                rankTile(c, index: i)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }
                        }
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 156)
            }
            .background(T.bg.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear(perform: load)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func load() {
        guard cards.isEmpty, !loading else { return }
        loading = true
        Api.shared.rankCards { list in
            loading = false
            cards = list
        }
    }

    // MARK: - 带歌曲数据的榜：榜名 + 更新频率 + 封面 + 前三首

    private func rankCard(_ c: RankCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(c.name)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(T.text)
                    .lineLimit(1)
                if !c.tag.isEmpty {
                    Text(c.tag)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(T.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(T.accent.opacity(0.12), in: Capsule())
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if !c.update.isEmpty {
                    Text(c.update)
                        .font(.system(size: 12))
                        .foregroundColor(T.sub)
                        .lineLimit(1)
                }
            }

            HStack(alignment: .top, spacing: 12) {
                KCover(url: c.cover, size: 88, radius: 8)

                VStack(alignment: .leading, spacing: 12) {
                    if c.songs.isEmpty {
                        Text("暂无试听数据")
                            .font(.system(size: 12))
                            .foregroundColor(T.sub)
                    } else {
                        ForEach(c.songs) { s in
                            HStack(spacing: 8) {
                                Text("\(s.rank)")
                                    .font(.system(size: 15, weight: .heavy))
                                    .foregroundColor(s.rank == 1 ? T.accent : T.sub)
                                    .frame(width: 13, alignment: .leading)
                                Text(s.name)
                                    .font(.system(size: 15, weight: s.rank == 1 ? .semibold : .regular))
                                    .foregroundColor(T.text)
                                    .lineLimit(1)
                                Text(s.singer)
                                    .font(.system(size: 13))
                                    .foregroundColor(T.sub)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(12)
        .background(T.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 只有封面数据的榜：三列方块

    private func rankTile(_ c: RankCard, index: Int) -> some View {
        ZStack {
            tileBackdrop(c, index: index)

            LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.18), .black.opacity(0.55)],
                           startPoint: .top,
                           endPoint: .bottom)

            Text(c.name)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                .padding(.horizontal, 8)
                .offset(y: -2)

            VStack {
                Spacer()
                HStack(spacing: 4) {
                    if c.playCount > 0 {
                        Image(systemName: "play.fill").font(.system(size: 9, weight: .bold))
                        Text(numText(c.playCount)).font(.system(size: 11, weight: .medium))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.95))
                }
                .foregroundColor(.white.opacity(0.95))
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private func tileBackdrop(_ c: RankCard, index: Int) -> some View {
        if c.cover.hasPrefix("http") {
            LazyImage(url: URL(string: c.cover)) { state in
                if let img = state.image {
                    img.resizable().scaledToFill()
                } else {
                    fallbackGradient(index)
                }
            }
        } else {
            fallbackGradient(index)
        }
    }

    private func fallbackGradient(_ index: Int) -> some View {
        let pairs: [[Color]] = [
            [Color(hex: 0xFF6A88), Color(hex: 0xFF3B5C)],
            [Color(hex: 0x7C6CF5), Color(hex: 0x4A3BD8)],
            [Color(hex: 0x36C6C0), Color(hex: 0x14897F)],
            [Color(hex: 0xFFA63D), Color(hex: 0xF2761B)],
            [Color(hex: 0x5B8DEF), Color(hex: 0x2C55C0)],
            [Color(hex: 0x9B7BFF), Color(hex: 0x6A45D6)]
        ]
        let p = pairs[index % pairs.count]
        return LinearGradient(colors: p, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct RankDetailView: View {
    let rankid: String
    let cid: String
    let title: String

    @EnvironmentObject var player: Player
    @Environment(\.dismiss) private var dismiss

    @State private var songs: [Song] = []
    @State private var meta = RankMeta()
    @State private var vols: [RankVol] = []
    @State private var curVolId = ""
    @State private var loading = false
    @State private var showVols = false
    @State private var showIntro = false
    @State private var pickYear = 2026
    @State private var pickVolId = ""
    /// 0 全部 / 1 无损 / 2 有 MV
    @State private var filter = 0
    /// 状态栏高度：头图要顶到屏幕最上沿，返回按钮得自己让开刘海
    @State private var safeTop: CGFloat = 47
    /// 当前滚动偏移（UIScrollView contentOffset.y），用来判断导航条何时变实底
    @State private var scrollY: CGFloat = 0
    @StateObject private var sel = SelectModel()

    private var pickedSongs: [Song] { songs.filter { sel.picked.contains($0.hash) } }

    private var shown: [Song] {
        switch filter {
        case 1: return songs.filter { $0.quality == "无损" }
        case 2: return songs.filter { $0.hasMV == true }
        default: return songs
        }
    }

    private var losslessCount: Int { songs.filter { $0.quality == "无损" }.count }
    private var mvCount: Int { songs.filter { $0.hasMV == true }.count }

    private var nameText: String { meta.name.isEmpty ? title : meta.name }

    private var curVol: RankVol? {
        if let v = vols.first(where: { $0.id == curVolId }) { return v }
        return vols.first
    }

    /// 头部那行「2026-12-27 · 361期」
    private var volText: String {
        guard let v = curVol else { return "" }
        var d = v.date
        if let r = d.range(of: " 更新") { d.removeSubrange(r) }
        if let sp = d.firstIndex(of: " ") { d = String(d[..<sp]) }
        if d.isEmpty { return v.name }
        return v.name.isEmpty ? d : "\(d) · \(v.name)"
    }

    /// 头部滚过导航条底边后，导航条切到实底 + 居中标题
    private var pinned: Bool { scrollY > heroH - safeTop - 44 }

    private var navTitle: String {
        guard let v = curVol else { return nameText }
        return v.name.isEmpty ? nameText : "\(nameText) \(v.year)年\(v.name)"
    }

    private var years: [Int] {
        var seen: [Int] = []
        for v in vols where !seen.contains(v.year) { seen.append(v.year) }
        return seen
    }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    hero
                    actionRow
                    listHeader
                    rows
                    if songs.isEmpty { Hint(text: loading ? "加载中…" : "这个榜单暂时没有数据") }
                }
                .padding(.bottom, 156)
            }
            .background(T.bg.ignoresSafeArea())
            .ignoresSafeArea(edges: .top)


            navBar
        }
        .ignoresSafeArea(edges: .top)
        .navigationBarHidden(true)
        .overlay(alignment: .bottom) {
            if sel.selecting {
                SelectActionBar(pickedSongs: pickedSongs) { sel.close() }
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.easeOut(duration: 0.22), value: sel.selecting)
        .fullScreenCover(isPresented: $showVols) { volPanel }
        .fullScreenCover(isPresented: $showIntro) { introPanel }
        .onChange(of: sel.selecting) { v in Player.shared.miniBarHidden = v }
        .onDisappear { Player.shared.miniBarHidden = false }
        .onAppear {
            if let w = UIApplication.shared.windows.first { safeTop = w.safeAreaInsets.top }
            load()
        }
    }

    // MARK: - 头部大图

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            GeometryReader { geo in
                bannerImage
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }

            LinearGradient(stops: [
                .init(color: Color.black.opacity(0.32), location: 0.0),
                .init(color: Color.black.opacity(0.10), location: 0.16),
                .init(color: Color.black.opacity(0.0), location: 0.30),
                .init(color: Color.black.opacity(0.0), location: 0.46),
                .init(color: T.bg.opacity(0.70), location: 0.78),
                .init(color: T.bg, location: 1.0)
            ], startPoint: .top, endPoint: .bottom)

            VStack(spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(nameText)
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundColor(T.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Button {
                        showIntro = true
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 15))
                            .foregroundColor(T.sub)
                    }
                    .buttonStyle(.plain)
                }

                if !volText.isEmpty {
                    Button {
                        prepareVolPick()
                        showVols = true
                    } label: {
                        HStack(spacing: 3) {
                            Text(volText)
                                .font(.system(size: 13))
                                .foregroundColor(T.sub)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(T.sub)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
        }
        .frame(height: heroH)
        .frame(maxWidth: .infinity)
        .clipped()
        .background(ScrollOffsetReader { y in
            if abs(y - scrollY) > 0.4 { scrollY = y }
        })
    }

    /// 头图高度含状态栏，图片从屏幕最上沿开始
    private var heroH: CGFloat { 300 + safeTop }

    /// 榜单第一首歌的封面当头部大图，还没拉到歌时用榜单自带的封面兜底
    private var heroCover: String {
        if let c = songs.first?.cover, !c.isEmpty { return coverBig(c, size: "1080") }
        if !meta.cover.isEmpty { return meta.cover }
        return meta.banner
    }

    @ViewBuilder
    private var bannerImage: some View {
        let raw = heroCover
        if let u = URL(string: raw), raw.hasPrefix("http") {
            LazyImage(url: u) { st in
                if let img = st.image {
                    img.resizable().scaledToFill()
                } else {
                    bannerPlaceholder
                }
            }
        } else {
            bannerPlaceholder
        }
    }

    private var bannerPlaceholder: some View {
        ZStack {
            Rectangle().fill(T.brandGradient)
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 38, weight: .bold))
                .foregroundColor(.white.opacity(0.35))
        }
    }

    // MARK: - 播放 / 下载

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button {
                guard !shown.isEmpty else { return }
                player.play(shown, at: 0, from: nameText)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill").font(.system(size: 13, weight: .bold))
                    Text("播放全部").font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(T.brandGradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(shown.isEmpty)
            .opacity(shown.isEmpty ? 0.4 : 1)

            Button {
                guard !shown.isEmpty else { return }
                for s in shown { DL.shared.download(s) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle").font(.system(size: 14, weight: .semibold))
                    Text("下载全部").font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(T.text)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(T.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(shown.isEmpty)
            .opacity(shown.isEmpty ? 0.4 : 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    // MARK: - 歌曲数 + 筛选

    private var listHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("\(shown.count) 首歌曲")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(T.text)
                Spacer(minLength: 0)
                Button {
                    if sel.selecting { sel.close() } else { sel.selecting = true }
                } label: {
                    Image(systemName: "checklist")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(sel.selecting ? T.accent : T.sub)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                chip("全部 \(songs.count)", 0)
                if losslessCount > 0 { chip("无损 \(losslessCount)", 1) }
                if mvCount > 0 { chip("MV \(mvCount)", 2) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 4)
    }

    private func chip(_ text: String, _ value: Int) -> some View {
        Button {
            filter = value
        } label: {
            Text(text)
                .font(.system(size: 12, weight: filter == value ? .semibold : .regular))
                .foregroundColor(filter == value ? T.accent : T.dim)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(filter == value ? T.accent.opacity(0.12) : T.fill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func tags(for s: Song) -> [String] {
        var out: [String] = []
        if let t = s.chartTag { out.append(t) }
        if let q = s.quality { out.append(q) }
        if s.hasMV == true { out.append("MV") }
        return out
    }

    private var rows: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, s in
                SongRow(song: s,
                        index: i,
                        songs: shown,
                        source: nameText,
                        large: true,
                        ranking: i + 1,
                        tags: tags(for: s),
                        selecting: sel.selecting,
                        selected: sel.picked.contains(s.hash),
                        onToggleSelect: { sel.toggle(s.hash) })
                    .padding(.horizontal, 16)
            }
        }
        .padding(.top, 4)
    }

    // MARK: - 固定导航条

    private var navBar: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: safeTop)
            navBarRow
        }
        .background(pinned ? T.bg : Color.clear)
        .animation(.easeInOut(duration: 0.15), value: pinned)
    }

    private var navBarRow: some View {
        ZStack {
            HStack(spacing: 10) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(pinned ? T.text : .white)
                        .frame(width: 34, height: 34)
                        .background(pinned ? Color.clear : Color.black.opacity(0.3), in: Circle())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)

                Menu {
                    Button {
                        guard !shown.isEmpty else { return }
                        player.play(shown, at: 0, from: nameText)
                    } label: { Label("从头播放", systemImage: "play.fill") }
                    Button {
                        player.playNext(shown)
                    } label: { Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward") }
                    Button {
                        player.enqueue(shown)
                    } label: { Label("添加到播放队列", systemImage: "text.badge.plus") }
                    Button {
                        for s in shown { DL.shared.download(s) }
                    } label: { Label("下载全部", systemImage: "arrow.down.circle") }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(pinned ? T.text : .white)
                        .frame(width: 34, height: 34)
                        .background(pinned ? Color.clear : Color.black.opacity(0.3), in: Circle())
                }
            }
            .padding(.horizontal, 14)

            if pinned {
                Text(navTitle)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(T.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 64)
            }
        }
        .frame(height: 44)
    }

    // MARK: - 往期 / 介绍

    /// 期数选择面板：自绘底部面板，上圆角 18、左右铺满
    private var volPanel: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture { showVols = false }

            VStack(spacing: 0) {
                Capsule().fill(T.sub.opacity(0.35))
                    .frame(width: 36, height: 5)
                    .padding(.top, 8)
                    .padding(.bottom, 2)

                HStack {
                    Button("取消") { showVols = false }
                        .font(.system(size: 15))
                        .foregroundColor(T.sub)
                        .frame(width: 60, alignment: .leading)
                    Spacer(minLength: 0)
                    Text("期数选择")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(T.text)
                    Spacer(minLength: 0)
                    Button("确定") { confirmVol() }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(T.accent)
                        .frame(width: 60, alignment: .trailing)
                }
                .padding(.horizontal, 16)
                .frame(height: 52)

                Divider().opacity(0.5)
                yearChips
                Divider().opacity(0.4)
                volList
            }
            .frame(height: 540)
            .frame(maxWidth: .infinity)
            .background(T.bg)
            .clipShape(TopRoundedShape(radius: 18))
        }
        .ignoresSafeArea(edges: .bottom)
        .kClearCoverBackground()
    }

    private var yearChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(years, id: \.self) { y in
                    Button {
                        pickYear = y
                    } label: {
                        Text(verbatim: String(y) + "年")
                            .font(.system(size: 13, weight: pickYear == y ? .semibold : .regular))
                            .foregroundColor(pickYear == y ? .white : T.dim)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(pickYear == y ? T.accent : T.fill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var volList: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(pickVols) { v in
                    Button {
                        pickVolId = v.id
                    } label: {
                        HStack(spacing: 10) {
                            Text(verbatim: v.name)
                                .font(.system(size: 15, weight: pickVolId == v.id ? .semibold : .regular))
                                .foregroundColor(pickVolId == v.id ? T.accent : T.text)
                            Spacer(minLength: 0)
                            Text(volDate(v))
                                .font(.system(size: 12))
                                .foregroundColor(T.sub)
                            if pickVolId == v.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 15))
                                    .foregroundColor(T.accent)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(pickVolId == v.id ? T.accent.opacity(0.08) : Color.clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 30)
        }
        .onChange(of: pickYear) { y in
            if let first = vols.first(where: { $0.year == y }) { pickVolId = first.id }
        }
    }

    /// 当前选中年份下的期数
    private var pickVols: [RankVol] {
        vols.filter { $0.year == pickYear }
    }

    private func prepareVolPick() {
        let v = curVol ?? vols.first
        pickYear = v?.year ?? (years.first ?? 2026)
        pickVolId = v?.id ?? ""
    }

    private func confirmVol() {
        showVols = false
        if let v = vols.first(where: { $0.id == pickVolId }) { pick(v) }
    }

    /// 期数后面的日期，去掉「第 N 期 / 更新」这类尾巴
    private func volDate(_ v: RankVol) -> String {
        var d = v.date
        if let r = d.range(of: " 更新") { d.removeSubrange(r) }
        if let r = d.range(of: " 第") { d.removeSubrange(r) }
        if let sp = d.firstIndex(of: " ") { d = String(d[..<sp]) }
        return d
    }

    private var introPanel: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture { showIntro = false }

            VStack(spacing: 0) {
                Capsule().fill(T.sub.opacity(0.35))
                    .frame(width: 36, height: 5)
                    .padding(.top, 8)
                    .padding(.bottom, 8)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(nameText)
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundColor(T.text)
                        if !volText.isEmpty {
                            Text(volText)
                                .font(.system(size: 12))
                                .foregroundColor(T.sub)
                        }
                        Text(meta.intro.isEmpty ? "这个榜单暂时没有介绍" : meta.intro)
                            .font(.system(size: 14))
                            .foregroundColor(T.text.opacity(0.85))
                            .lineSpacing(5)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .padding(.bottom, 30)
                }
            }
            .frame(height: 420)
            .frame(maxWidth: .infinity)
            .background(T.bg)
            .clipShape(TopRoundedShape(radius: 18))
        }
        .ignoresSafeArea(edges: .bottom)
        .kClearCoverBackground()
    }

    // MARK: - 数据

    private func load() {
        guard songs.isEmpty, !loading else { return }
        loading = true
        Api.shared.rankMeta(rankid: rankid) { m in meta = m }
        Api.shared.rankVols(rankid: rankid) { list in
            vols = list
            if curVolId.isEmpty { curVolId = list.first?.id ?? "" }
        }
        Api.shared.rankSongs(rankid: rankid, cid: cid) { list in
            loading = false
            songs = list
        }
    }

    private func pick(_ v: RankVol) {
        showVols = false
        guard v.id != curVolId || songs.isEmpty else { return }
        curVolId = v.id
        loading = true
        Api.shared.rankSongs(rankid: rankid, cid: v.id) { list in
            loading = false
            filter = 0
            sel.close()
            songs = list
        }
    }
}

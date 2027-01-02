import SwiftUI

struct MineView: View {
    @EnvironmentObject var store: Store
    var onLogin: () -> Void
    /// 点「排行榜」这类 Tab 页入口时切 Tab
    var onTab: (Int) -> Void = { _ in }

    @State private var mine: [Tile] = []
    @State private var loaded = false
    @State private var gradePoint = 0
    @State private var gradeNeed = 0
    @State private var gradePercent = 0
    @State private var vipLabel = ""
    @State private var vipEnd = ""
    @State private var statsLoaded = false

    private let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    PageHeader(title: "我的", inset: 0) {
                        NavigationLink(destination: SettingsView()) {
                            Image(systemName: "gearshape")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(T.dim)
                                .frame(width: 38, height: 38)
                                .background(T.fill, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    if store.loggedIn {
                        hero
                        statsCard
                    } else {
                        loginBanner
                    }
                    sectionTitle("我的内容")
                    quickGrid
                    recentBlock
                    if store.loggedIn { mineBlock }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 156)
            }
            .background(T.bg.ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear {
                if store.loggedIn && !loaded { loadMine() }
                if store.loggedIn && !statsLoaded { loadStats() }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    /// 听歌等级 / 会员状态：等级点券来自 /user/grade/info，会员来自 /user/vip/detail
    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text("听歌等级")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(T.text)
                Text(vipLabel.isEmpty ? "普通用户" : vipLabel)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(T.accentDeep)
                    .padding(.horizontal, 8)
                    .frame(height: 20)
                    .background(T.accentSoft, in: Capsule())
                Spacer(minLength: 0)
                if gradePoint > 0 {
                    Text("\(numText(gradePoint)) 经验")
                        .font(.system(size: 11))
                        .foregroundColor(T.dim)
                }
            }
            ProgressView(value: Double(gradePercent), total: 100)
                .tint(T.accent)
            Text(statsDetail)
                .font(.system(size: 10))
                .foregroundColor(T.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .kCard(14)
    }

    /// 未登录时的轻量登录入口（账号卡片、等级、歌单这些都藏起来）
    private var loginBanner: some View {
        Button {
            onLogin()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 19))
                    .foregroundColor(T.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("登录酷狗账号")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(T.text)
                    Text("登录后显示我的歌单、云盘与听歌等级")
                        .font(.system(size: 11))
                        .foregroundColor(T.sub)
                }
                Spacer(minLength: 0)
                Text("去登录")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(T.accent)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(T.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var statsDetail: String {
        var parts: [String] = []
        if gradeNeed > 0 { parts.append("本级 \(numText(gradeNeed)) 经验，已完成 \(gradePercent)%") }
        if !vipEnd.isEmpty { parts.append("会员到期 \(vipEnd)") }
        if parts.isEmpty { parts.append("登录后可以看到听歌等级与会员状态") }
        return parts.joined(separator: " · ")
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                if store.avatar.isEmpty {
                    Circle().fill(Color.white.opacity(0.16)).frame(width: 66, height: 66)
                        .overlay(Image(systemName: "person.fill").font(.system(size: 24)).foregroundColor(.white.opacity(0.85)))
                } else {
                    KCover(url: store.avatar, size: 66, radius: 33)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(store.loggedIn ? (store.nickname.isEmpty ? "已登录" : store.nickname) : "未登录")
                        .font(.system(size: 21, weight: .heavy))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(store.loggedIn ? "uid \(store.userId)" : "登录后同步歌单与收藏")
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.65))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Button { onLogin() } label: {
                    Text(store.loggedIn ? "切换" : "登录")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.18), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                heroStat("\(store.favHashes.count)", "收藏")
                Rectangle().fill(Color.white.opacity(0.16)).frame(width: 1, height: 22)
                heroStat("\(store.downloads.count)", "已下载")
                Rectangle().fill(Color.white.opacity(0.16)).frame(width: 1, height: 22)
                heroStat("\(store.recent.count)", "最近播放")
            }
        }
        .padding(16)
        .background(
            ZStack {
                T.brandGradient
                LinearGradient(colors: [Color.black.opacity(0.26), Color.black.opacity(0.04)],
                               startPoint: .bottom, endPoint: .top)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: T.r.card, style: .continuous))
        .shadow(color: T.accent.opacity(0.22), radius: 18, y: 8)
    }

    private func heroStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 15, weight: .heavy)).foregroundColor(.white)
            Text(label).font(.system(size: 10.5)).foregroundColor(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 快捷入口

    private let cols2 = [GridItem(.flexible(), spacing: 10),
                         GridItem(.flexible(), spacing: 10)]

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 17, weight: .bold))
            .foregroundColor(T.text)
            .padding(.top, 2)
    }

    private var quickGrid: some View {
        LazyVGrid(columns: cols2, spacing: 10) {
            NavigationLink(destination: DownloadsView()) {
                shortcut("arrow.down.circle.fill", "本地歌曲",
                         store.downloads.isEmpty ? "离线播放" : "\(store.downloads.count) 首",
                         Color(hex: 0x2FAE8F))
            }
            .buttonStyle(.plain)

            NavigationLink(destination: FavoritesView()) {
                shortcut("heart.fill", "我的收藏",
                         store.favHashes.isEmpty ? "还没有收藏" : "\(store.favHashes.count) 首",
                         Color(hex: 0xE05B67))
            }
            .buttonStyle(.plain)

            NavigationLink(destination: RecentView()) {
                shortcut("clock.arrow.circlepath", "播放历史",
                         store.recent.isEmpty ? "还没有记录" : "\(store.recent.count) 首",
                         Color(hex: 0xE39A43))
            }
            .buttonStyle(.plain)

            NavigationLink(destination: AllPlaylistsView()) {
                shortcut("square.grid.2x2.fill", "歌单广场",
                         "按分类找歌单", T.accent)
            }
            .buttonStyle(.plain)

            Button { onTab(1) } label: {
                shortcut("chart.bar.fill", "排行榜",
                         "看看现在在流行什么", Color(hex: 0x6D7AE8))
            }
            .buttonStyle(.plain)

            if store.loggedIn {
                NavigationLink(destination: CloudView()) {
                    shortcut("cloud.fill", "云盘", "上传与收藏的音乐", Color(hex: 0x4C9BEA))
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink(destination: DailyView()) {
                    shortcut("calendar", "每日推荐", "登录后按口味更新", T.violet)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func shortcut(_ icon: String, _ title: String,
                          _ sub: String, _ tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(T.text)
                    .lineLimit(1)
                Text(sub)
                    .font(.system(size: 10))
                    .foregroundColor(T.sub)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(T.sub.opacity(0.7))
        }
        .padding(.horizontal, 11)
        .frame(height: 60)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(T.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(T.line, lineWidth: 1)
        )
    }

    /// 线上歌单 + 本机收藏的歌单（按 id 去重）
    private var mergedMine: [Tile] {
        var seen = Set<String>()
        var out: [Tile] = []
        for t in mine { seen.insert(t.id); out.append(t) }
        for f in store.favPlaylists where !seen.contains(f.id) {
            seen.insert(f.id)
            out.append(Tile(id: f.id, name: f.name, cover: f.cover, sub: "", kind: 1))
        }
        return out
    }

    private var mineBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionTitle("我的歌单")
                Spacer()
                if !store.loggedIn {
                    Button("登录查看") { onLogin() }
                        .font(.system(size: 12)).foregroundColor(T.accent)
                }
            }
            if mergedMine.isEmpty {
                Hint(text: store.loggedIn ? (loaded ? "没拉到歌单" : "读取中…") : "登录后这里会列出你创建和收藏的歌单")
            } else {
                LazyVGrid(columns: cols, spacing: 18) {
                    ForEach(mergedMine) { t in
                        NavigationLink(destination: PlaylistView(id: t.id, title: t.name)) {
                            TileCard(tile: t)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: 最近听过（对齐飞牛的横滑卡 + 播放全部）

    private var recentBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                sectionTitle("最近听过")
                Spacer()
                if !store.recent.isEmpty {
                    NavigationLink(destination: RecentView()) {
                        Text("全部").font(.system(size: 12)).foregroundColor(T.dim)
                    }
                    .buttonStyle(.plain)
                    Button { Player.shared.play(store.recent, at: 0, from: "最近听过") } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill").font(.system(size: 9))
                            Text("播放全部").font(.system(size: 12))
                        }
                        .foregroundColor(T.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            if store.recent.isEmpty {
                Hint(text: "放过歌之后这里会有记录")
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        let list = Array(store.recent.prefix(10))
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, s in
                            Button { Player.shared.play(list, at: i, from: "最近听过") } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    KCover(url: s.cover, size: 92, radius: 12)
                                    Text(s.name)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(T.text)
                                        .lineLimit(1)
                                    Text(s.singer)
                                        .font(.system(size: 10))
                                        .foregroundColor(T.sub)
                                        .lineLimit(1)
                                }
                                .frame(width: 92, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func loadMine() {
        Api.shared.myPlaylists { list in
            mine = list
            loaded = true
        }
    }

    /// 听歌等级 + 会员状态（/user/grade/info、/user/vip/detail）
    private func loadStats() {
        guard !statsLoaded else { return }
        statsLoaded = true
        Api.shared.userGrade { point, need, percent in
            gradePoint = point
            gradeNeed = need
            gradePercent = max(0, min(100, percent))
        }
        Api.shared.userVip { isVip, label, end in
            vipLabel = isVip ? label : "普通用户"
            vipEnd = end
        }
    }
}

// MARK: - 我的收藏（本地收藏的歌，按 hash 存）

struct FavoritesView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var player: Player
    @StateObject private var sel = SelectModel()

    private var list: [Song] {
        store.recent.filter { store.favHashes.contains($0.hash) }
    }
    private var pickedSongs: [Song] { list.filter { sel.picked.contains($0.hash) } }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if store.favHashes.isEmpty {
                    Hint(text: "还没收藏歌。歌曲行的爱心就是收藏")
                } else if list.isEmpty {
                    Hint(text: "收藏过 \(store.favHashes.count) 首，但本机只留了最近播放的歌信息\n放过这些歌之后会显示在这里")
                } else {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, s in
                        SongRow(
                            song: s,
                            index: i,
                            songs: list,
                            large: true,
                            selecting: sel.selecting,
                            selected: sel.picked.contains(s.hash),
                            onToggleSelect: { sel.toggle(s.hash) }
                        )
                        .padding(.leading, 16)
                        .padding(.trailing, 16)
                    }
                }
            }
            .padding(.bottom, 156)
        }
        .background(T.bg.ignoresSafeArea())
        .kNav("我的收藏")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                SelectToolbar(sel: sel, allSongs: list) {
                    player.play(list, at: 0, from: "我的收藏")
                }
            }
        }
        .overlay(alignment: .bottom) {
            if sel.selecting {
                SelectActionBar(pickedSongs: pickedSongs) { sel.close() }
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.easeOut(duration: 0.22), value: sel.selecting)
        .onChange(of: sel.selecting) { v in Player.shared.miniBarHidden = v }
        .onDisappear { Player.shared.miniBarHidden = false }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var quality = "auto"
    @State private var theme = "auto"
    @State private var playerStyle = "classic"
    @State private var cache: CacheStats?
    @State private var scanning = true
    @State private var clearing: CacheKind?
    @State private var clearingAll = false
    @State private var confirmAll = false
    @State private var confirmKind: CacheKind?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                playbackCard
                playerStyleCard
                appearanceCard
                storageCard
                if store.loggedIn { logoutCard }
                aboutLink
            }
            .padding(16)
            .padding(.bottom, 156)
        }
        .background(T.bg.ignoresSafeArea())
        .kNav("设置")
        .onAppear {
            // 关键：先对齐本地状态，再挂载 onChange，避免打开设置时误触发 reloadCurrent
            quality = store.quality
            theme = store.theme
            playerStyle = store.playerStyle
            reloadCache()
        }
        .confirmationDialog("清理全部缓存？", isPresented: $confirmAll, titleVisibility: .visible) {
            Button("清理全部", role: .destructive) { clearAll() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("歌词、边听边缓存的歌曲、封面和接口数据都会清掉；已下载的歌曲不会删除。")
        }
        .confirmationDialog(confirmKind.map { "清理\($0.title)？" } ?? "清理缓存？",
                            isPresented: Binding(
                                get: { confirmKind != nil },
                                set: { if !$0 { confirmKind = nil } }
                            ),
                            titleVisibility: .visible) {
            if let kind = confirmKind {
                Button("清理\(kind.title)", role: .destructive) { clear(kind) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(confirmKind?.note ?? "")
        }
    }

    private var playbackCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("播放")
            KSegmented(labels: ["自动", "128K", "320K", "无损"],
                       tags: ["auto", "128", "320", "flac"],
                       selection: $quality)
                .onChange(of: quality) { v in
                    // onAppear 对齐状态时也会触发 onChange；相同值不能重新加载当前歌曲
                    guard v != store.quality else { return }
                    store.quality = v
                    Player.shared.reloadCurrent(keepPosition: true)
                }
            Text("切换音质会重新加载当前歌曲，这是正常的一次缓冲；进入设置页本身不会再触发重载。")
                .font(.system(size: 10))
                .foregroundColor(T.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard(14)
    }

    private var playerStyleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("播放页")
            KSegmented(labels: ["经典", "Primuse 式"],
                       tags: ["classic", "primuse"],
                       selection: $playerStyle)
                .onChange(of: playerStyle) { v in
                    guard v != store.playerStyle else { return }
                    store.playerStyle = v
                }
            Text("两种风格的播放能力一致：封面 / 歌词双面、进度拖动、收藏、评论、队列、音质、定时、歌词设置都能用。Primuse 式另有快进快退 15 秒、倍速和独立的随机 / 循环键。")
                .font(.system(size: 10))
                .foregroundColor(T.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard(14)
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("外观")
            KSegmented(labels: ["跟随系统", "浅色", "深色"],
                       tags: ["auto", "light", "dark"],
                       selection: $theme)
                .onChange(of: theme) { v in
                    guard v != store.theme else { return }
                    store.theme = v
                }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard(14)
    }

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                sectionLabel("存储与缓存")
                Spacer(minLength: 0)
                if scanning {
                    ProgressView().scaleEffect(0.72)
                } else {
                    Text(sizeText(cache?.totalBytes ?? 0))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(T.dim)
                }
            }

            if let cache = cache {
                VStack(spacing: 0) {
                    cacheRow(.lyrics, bytes: cache.lyricBytes, count: cache.lyricCount)
                    cacheDivider
                    cacheRow(.songs, bytes: cache.songBytes, count: cache.songCount)
                    cacheDivider
                    cacheRow(.covers, bytes: cache.coverBytes, count: cache.coverCount)
                    cacheDivider
                    cacheRow(.api, bytes: cache.apiBytes, count: cache.apiCount)
                }
            } else {
                Hint(text: "正在统计缓存…")
            }

            Button { confirmAll = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .semibold))
                    Text(clearingAll ? "清理中…" : "清理全部缓存")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(.red)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(Color.red.opacity(0.07), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(clearing != nil || clearingAll || scanning)
            .opacity(clearing != nil || clearingAll || scanning ? 0.5 : 1)

            Text("歌词 / 歌曲 / 封面 / 接口数据可以单独清理；歌曲缓存只清边听边缓存，不影响已下载歌曲。")
                .font(.system(size: 10))
                .foregroundColor(T.sub)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard(16)
    }

    private var cacheDivider: some View {
        Rectangle()
            .fill(T.line)
            .frame(height: 0.5)
            .padding(.leading, 42)
    }

    private func cacheRow(_ kind: CacheKind, bytes: Int64, count: Int) -> some View {
        HStack(spacing: 11) {
            Image(systemName: cacheIcon(kind))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(T.accent)
                .frame(width: 32, height: 32)
                .background(T.accentSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(T.text)
                Text(kind.note)
                    .font(.system(size: 10))
                    .foregroundColor(T.sub)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(sizeText(bytes))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(T.dim)
                Text(countText(kind, count))
                    .font(.system(size: 9.5))
                    .foregroundColor(T.sub)
            }
            Button { confirmKind = kind } label: {
                Image(systemName: clearing == kind ? "hourglass" : "trash")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.red.opacity(0.82))
                    .frame(width: 30, height: 30)
                    .background(Color.red.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(clearing != nil || clearingAll)
        }
        .padding(.vertical, 9)
    }

    private func cacheIcon(_ kind: CacheKind) -> String {
        switch kind {
        case .lyrics: return "text.quote"
        case .songs: return "waveform"
        case .covers: return "photo"
        case .api: return "cylinder.split.1x2"
        }
    }

    private func countText(_ kind: CacheKind, _ n: Int) -> String {
        switch kind {
        case .lyrics: return "\(n) 个"
        case .songs: return "\(n) 首"
        case .covers: return "\(n) 张"
        case .api: return "\(n) 项"
        }
    }

    private func sizeText(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 KB" }
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowedUnits = [.useKB, .useMB, .useGB]
        return f.string(fromByteCount: bytes)
    }

    private var logoutCard: some View {
        Button {
            store.logout()
        } label: {
            Text("退出登录")
                .font(.system(size: 14))
                .foregroundColor(.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(T.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var aboutLink: some View {
        NavigationLink(destination: AboutView()) {
            HStack {
                Text("关于青岑音乐")
                    .font(.system(size: 14))
                    .foregroundColor(T.text)
                Spacer()
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                    .font(.system(size: 12))
                    .foregroundColor(T.sub)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(T.sub)
            }
            .padding(14)
            .kCard(14)
        }
        .buttonStyle(.plain)
    }

    private func reloadCache() {
        scanning = true
        CacheManager.shared.scan { s in
            cache = s
            scanning = false
        }
    }

    private func clear(_ kind: CacheKind) {
        guard clearing == nil, !clearingAll else { return }
        clearing = kind
        confirmKind = nil
        CacheManager.shared.clear(kind) { s in
            cache = s
            clearing = nil
        }
    }

    private func clearAll() {
        guard clearing == nil, !clearingAll else { return }
        clearingAll = true
        confirmAll = false
        CacheManager.shared.clearAll { s in
            cache = s
            clearingAll = false
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(T.accent).frame(width: 3, height: 11)
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundColor(T.dim)
        }
    }
}

struct AboutView: View {
    @State private var versionTaps = 0
    @State private var showApi = false
    @State private var lastTap = Date.distantPast

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(v) (\(b))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .fill(T.brandGradient)
                        Image(systemName: "music.note")
                            .font(.system(size: 25, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .frame(width: 62, height: 62)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("青岑音乐")
                            .font(.system(size: 21, weight: .heavy))
                            .foregroundColor(T.text)
                        Text("SwiftUI 自用音乐客户端")
                            .font(.system(size: 11.5))
                            .foregroundColor(T.dim)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("说明")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(T.text)
                    Text("接口走自建 KuGouMusicApi，登录态、收藏和播放记录只保存在本机。这个版本没有做公开分发，只用于个人自签安装。")
                        .font(.system(size: 12))
                        .foregroundColor(T.dim)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .kCard(14)

                Button { tapVersion() } label: {
                    HStack {
                        Text("版本")
                            .font(.system(size: 13))
                            .foregroundColor(T.dim)
                        Spacer()
                        Text(version)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(T.sub)
                    }
                    .padding(14)
                    .contentShape(Rectangle())
                    .kCard(14)
                }
                .buttonStyle(.plain)

                if showApi {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("开发者")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(T.dim)
                        NavigationLink(destination: ApiConsoleView()) {
                            HStack(spacing: 11) {
                                Image(systemName: "terminal.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(T.accent)
                                    .frame(width: 32, height: 32)
                                    .background(T.accentSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("API 控制台")
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundColor(T.text)
                                    Text("\(ApiCatalog.count) 个上游接口，可逐个调用")
                                        .font(.system(size: 10))
                                        .foregroundColor(T.sub)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(T.sub)
                            }
                            .padding(12)
                            .kCard(14)
                        }
                        .buttonStyle(.plain)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(16)
        }
        .background(T.bg.ignoresSafeArea())
        .kNav("关于")
    }

    /// 连续点 8 次版本号才显示 API 控制台，避免平时误触
    private func tapVersion() {
        let now = Date()
        if now.timeIntervalSince(lastTap) > 2 { versionTaps = 0 }
        lastTap = now
        versionTaps += 1
        if versionTaps >= 8 {
            versionTaps = 0
            withAnimation(.easeOut(duration: 0.2)) { showApi = true }
        }
    }
}

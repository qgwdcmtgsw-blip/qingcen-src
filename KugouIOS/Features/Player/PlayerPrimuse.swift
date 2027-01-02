import SwiftUI
import UIKit

// MARK: - Primuse 式播放页（设置里「播放页」可切回经典版）
//
// 结构：封面打底的整屏，上面是封面 / 歌词两个面（点封面上滑到歌词），
// 下面是紧贴底部的歌名行、进度条、控制键、工具行。功能与经典版一致，
// 另外多了快进快退 15 秒、倍速、独立的随机 / 循环键。

struct PlayerPrimuseView: View {
    @ObservedObject var player = Player.shared
    @ObservedObject var clock = Player.shared.clock
    @ObservedObject var store = Store.shared
    var onClose: (() -> Void)?

    /// 0 封面 1 歌词
    @State private var face = 0
    @State private var art: UIImage?
    @State private var artKey = ""
    @State private var tintTop = Color(hex: 0x343B45)
    @State private var tintBottom = Color(hex: 0x0A0C10)
    @State private var showMore = false
    @State private var showTimer = false
    @State private var showSpeed = false
    @State private var scrubbing = false
    @State private var draft: Double = 0
    @State private var showRemaining = false
    @State private var swipeX: CGFloat = 0
    @State private var pull: CGFloat = 0
    /// 黑胶唱片模式（封面面换成旋转的唱片）
    @State private var vinyl = false
    /// 歌词海报（渲染成图片后走系统分享）
    @State private var posterItem: PosterItem?

    private var song: Song? { player.current }
    private var liked: Bool { song.map { store.isFav($0.hash) } ?? false }
    private var total: Double { Double(max(clock.duration, 1)) }
    private var shownTime: Int { scrubbing ? Int(draft * total) : clock.currentTime }

    /// 屏幕尺寸与安全区：与经典播放页一致，整页按窗口实际大小固定，不用 GeometryReader
    /// （GeometryReader 会吃满父层给出的尺寸，一旦父层或背景被撑大，整页就跟着变宽）
    private static var win: (w: CGFloat, h: CGFloat, top: CGFloat, bottom: CGFloat) {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let win = scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first
        let b = win?.bounds.size ?? UIScreen.main.bounds.size
        let ins = win?.safeAreaInsets ?? UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0)
        // 拿不到安全区时按全面屏 / 非全面屏兜底
        let full = b.height >= 812
        return (max(b.width, 200), max(b.height, 320),
                ins.top > 0 ? ins.top : (full ? 47 : 20),
                ins.bottom > 0 ? ins.bottom : (full ? 34 : 0))
    }

    var body: some View {
        let g = Self.win
        ZStack(alignment: .top) {
            // 背景单独一层，固定成屏幕大小，不参与内容布局
            backdrop
                .frame(width: g.w, height: g.h)

            VStack(spacing: 0) {
                topBar
                faceArea
                bottom
            }
            .padding(.horizontal, 16)
            .padding(.top, g.top)
            .padding(.bottom, g.bottom + 4)
            .frame(width: g.w, height: g.h, alignment: .top)

            bottomOverlays
                .frame(width: g.w, height: g.h, alignment: .bottom)
        }
        .frame(width: g.w, height: g.h)
        .clipped()
        .offset(y: pull)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showMore) { moreSheet }
        .sheet(isPresented: $showTimer) { timerSheet }
        .sheet(isPresented: $showSpeed) { speedSheet }
        .sheet(item: $posterItem) { item in
            ShareSheet(items: [item.image])
        }
        .fullScreenCover(isPresented: $player.showRelated) { PlayerRelatedView(art: art) }
        .fullScreenCover(isPresented: $player.showComments) {
            CommentsView(target: .music(song?.albumAudioId ?? ""),
                         onClose: { player.showComments = false },
                         light: AppTheme.isLight)
        }
        .onAppear { loadArt() }
        .onChange(of: player.current?.hash) { _ in loadArt() }
    }

    // MARK: 队列 / 歌词设置浮层

    private var bottomOverlays: some View {
        ZStack(alignment: .bottom) {
            if player.showQueue {
                Color.black.opacity(0.45)
                    .transition(.opacity)
                    .onTapGesture { player.showQueue = false }
                QueuePanel(light: AppTheme.isLight, onClose: { player.showQueue = false })
                    .frame(height: Self.win.h * 0.68)
                    .clipShape(TopRoundedShape(radius: 20))
                    .transition(.move(edge: .bottom))
            }
            if player.showLyricSettings {
                Color.black.opacity(0.35)
                    .transition(.opacity)
                    .onTapGesture { player.showLyricSettings = false }
                LyricSettingsPanel(light: AppTheme.isLight)
                    .transition(.move(edge: .bottom))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .allowsHitTesting(player.showQueue || player.showLyricSettings)
        .animation(.spring(response: 0.38, dampingFraction: 0.88), value: player.showQueue)
    }

    // MARK: 背景

    private var backdrop: some View {
        let g = Self.win
        return ZStack {
            // 不透明底：否则中间那段半透明渐变会把下面的页面透出来
            Color(hex: 0x08090C)
            LinearGradient(colors: [tintTop, tintTop.opacity(0.55), tintBottom],
                           startPoint: .top, endPoint: .bottom)
                .opacity(0.96)
            if let img = art {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    // 关键：把模糊封面钉死在屏幕大小里，否则 scaledToFill 会把布局撑宽
                    .frame(width: g.w, height: g.h)
                    .clipped()
                    .blur(radius: face == 0 ? 40 : 55)
                    .overlay(Color.black.opacity(face == 0 ? 0.18 : 0.36))
                    .clipped()
            }
        }
        .frame(width: g.w, height: g.h)
        .clipped()
    }

    // MARK: 顶栏

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { close() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            VStack(spacing: 1) {
                Text(player.sourceName)
                    .font(.system(size: 10.5))
                    .foregroundColor(.white.opacity(0.55))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(Player.qualityLabel(store.quality))
                    if store.playbackSpeed != 1 { Text("· \(speedText(store.playbackSpeed))") }
                    if player.preciseSeekPending { Text("· 定位中") }
                }
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.38))
            }

            Spacer(minLength: 0)

            Button { showMore = true } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .gesture(
            DragGesture(minimumDistance: 18)
                .onChanged { g in
                    guard g.translation.height > 0,
                          abs(g.translation.width) < abs(g.translation.height) else { return }
                    pull = g.translation.height * 0.55
                }
                .onEnded { g in
                    if g.translation.height > 110 { close() }
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { pull = 0 }
                }
        )
    }

    // MARK: 封面面

    private var faceArea: some View {
        ZStack {
            if face == 0 {
                coverFace.transition(.opacity)
            } else {
                lyricFace.transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private var artSize: CGFloat {
        let g = Self.win
        let w = g.w - 32 - 24
        let h = g.h - g.top - g.bottom - 260
        return max(min(w, max(h, 160)), 140)
    }

    /// 黑胶唱片：封面当盘芯，跟着播放进度转，暂停就停在原地
    private func vinylDisc() -> some View {
        let size = artSize
        return ZStack {
            Circle()
                .fill(AngularGradient(gradient: Gradient(colors: [
                    Color(hex: 0x14171C), Color(hex: 0x24282F), Color(hex: 0x0E1013),
                    Color(hex: 0x1E2229), Color(hex: 0x14171C)
                ]), center: .center))
            ForEach(0..<4, id: \.self) { i in
                Circle()
                    .strokeBorder(Color.white.opacity(0.05), lineWidth: 1)
                    .padding(CGFloat(i + 1) * size * 0.045)
            }
            if let img = art {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size * 0.56, height: size * 0.56)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: size * 0.56, height: size * 0.56)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: size * 0.12))
                            .foregroundColor(.white.opacity(0.3))
                    )
            }
            Circle()
                .fill(Color(hex: 0x07080A))
                .frame(width: size * 0.03, height: size * 0.03)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(clock.rawTime * 24))
        .animation(.linear(duration: 0.3), value: clock.rawTime)
        .shadow(color: .black.opacity(0.5), radius: 26, x: 0, y: 16)
        .overlay(alignment: .topTrailing) { tonearm(size: size) }
        .contentShape(Circle())
        .onTapGesture {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { face = 1 }
        }
    }

    /// 唱臂：摆在唱片右上角，不跟着转
    private func tonearm(size: CGFloat) -> some View {
        VStack(spacing: 0) {
            Circle()
                .fill(Color.white.opacity(0.24))
                .frame(width: 10, height: 10)
            Capsule()
                .fill(LinearGradient(colors: [Color.white.opacity(0.44), Color.white.opacity(0.14)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 4, height: size * 0.36)
        }
        .rotationEffect(.degrees(-20), anchor: .top)
        .offset(x: -size * 0.04, y: -size * 0.05)
    }

    /// 把当前这几句歌词画成一张分享图
    private func makePoster() -> UIImage? {
        guard let s = song else { return nil }
        var lines: [(String, Bool)] = []
        let idx = player.lyric.lastIndex { $0.time <= clock.rawTime + LyricStyle.shared.offset } ?? -1
        if !player.lyric.isEmpty {
            let start = max(0, min(idx, player.lyric.count) - 1)
            let end = min(player.lyric.count, start + 4)
            if start < end {
                for i in start..<end {
                    let t = player.lyric[i].text.trimmingCharacters(in: .whitespaces)
                    if t.isEmpty { continue }
                    lines.append((t, i == idx))
                }
            }
        }
        if lines.isEmpty { lines = [(s.name, true)] }
        let view = LyricPosterView(art: art, name: s.name, singer: s.singer, lines: lines)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage
    }

    private var coverFace: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            if vinyl {
                vinylDisc()
            } else {
                artwork(size: artSize)
            }
            lyricPeek
            pageDots
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }

    private func artwork(size: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.06))
            if let img = art {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.2))
                    .foregroundColor(.white.opacity(0.28))
            }
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.42), radius: 26, x: 0, y: 16)
        .scaleEffect(swipeX == 0 ? 1 : 0.97)
        .offset(x: swipeX)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { face = 1 }
        }
        .gesture(
            DragGesture(minimumDistance: 14)
                .onChanged { g in
                    guard abs(g.translation.width) > abs(g.translation.height) else { return }
                    swipeX = g.translation.width * 0.9
                }
                .onEnded { g in
                    let dx = g.translation.width
                    guard abs(dx) > 80 else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { swipeX = 0 }
                        return
                    }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeIn(duration: 0.18)) { swipeX = dx > 0 ? 460 : -460 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                        swipeX = 0
                        if dx > 0 { player.prev() } else { player.next() }
                    }
                }
        )
    }

    /// 封面上压两行歌词，点一下进歌词面
    private var lyricPeek: some View {
        let lines = peekLines
        return VStack(spacing: 4) {
            if lines.isEmpty {
                Text(player.lyric.isEmpty ? "纯音乐，请欣赏" : "点封面看歌词")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.45))
            } else {
                Text(lines[0])
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(1)
                if lines.count > 1 {
                    Text(lines[1])
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.42))
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { face = 1 }
        }
    }

    private var peekLines: [String] {
        guard !player.lyric.isEmpty else { return [] }
        let t = clock.rawTime
        let i = player.lyric.lastIndex { $0.time <= t + LyricStyle.shared.offset } ?? 0
        var out: [String] = []
        if i < player.lyric.count { out.append(player.lyric[i].text) }
        if i + 1 < player.lyric.count { out.append(player.lyric[i + 1].text) }
        return out.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    // MARK: 歌词面

    private var lyricFace: some View {
        VStack(spacing: 0) {
            PlayerLyricPage(showsHeader: false)
            pageDots.padding(.top, 2)
        }
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<2, id: \.self) { i in
                Capsule()
                    .fill(Color.white.opacity(face == i ? 0.85 : 0.26))
                    .frame(width: face == i ? 14 : 6, height: 6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { face = i }
                    }
            }
        }
    }

    // MARK: 底部：歌名 / 进度 / 控制 / 工具

    private var bottom: some View {
        VStack(spacing: 10) {
            titleRow
            progressRow
            controlRow
            toolRow
        }
    }

    private var titleRow: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(song?.name ?? "还没在放歌")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 5) {
                    Text(song?.singer ?? "—")
                        .font(.system(size: 12.5))
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                    if player.sleepTimerEnd != nil {
                        Text("· 定时 \(player.sleepTimerText)")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.42))
                    }
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 0)
            Button {
                if let s = song { store.toggleFav(s.hash) }
            } label: {
                Image(systemName: liked ? "heart.fill" : "heart")
                    .font(.system(size: 17))
                    .foregroundColor(liked ? T.accent : Color.white.opacity(0.75))
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { player.showComments = true } label: {
                Image(systemName: "bubble.left")
                    .font(.system(size: 16))
                    .foregroundColor(.white.opacity(0.75))
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var progressRow: some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                let wd = max(geo.size.width, 1)
                let ratio = CGFloat(min(max(scrubbing ? draft : clock.progress, 0), 1))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.16)).frame(height: 3)
                    Capsule().fill(Color.white.opacity(0.92)).frame(width: wd * ratio, height: 3)
                    if scrubbing {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 13, height: 13)
                            .offset(x: min(max(wd * ratio - 6.5, 0), wd - 13))
                    }
                }
                .frame(height: 24)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { g in
                            let r = min(max(Double(g.location.x / wd), 0), 1)
                            if !scrubbing {
                                scrubbing = true
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            }
                            draft = r
                        }
                        .onEnded { _ in
                            scrubbing = false
                            player.seek(to: draft)
                        }
                )
            }
            .frame(height: 24)

            HStack(spacing: 6) {
                Text(mmss(shownTime))
                if player.preciseSeekPending {
                    Text("精确定位中…").foregroundColor(.white.opacity(0.72))
                }
                Spacer(minLength: 0)
                Text(showRemaining ? "-" + mmss(max(clock.duration - shownTime, 0)) : mmss(clock.duration))
            }
            .font(.system(size: 10.5).monospacedDigit())
            .foregroundColor(.white.opacity(0.5))
            .contentShape(Rectangle())
            .onTapGesture { showRemaining.toggle() }
        }
    }

    private var controlRow: some View {
        HStack {
            Button { toggleShuffle() } label: {
                icon("shuffle", on: player.repeatMode == 2)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Button { player.skip(by: -15) } label: {
                icon("gobackward.15", on: false, size: 21)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Button { player.toggle() } label: {
                ZStack {
                    Circle().fill(Color.white).frame(width: 62, height: 62)
                    Image(systemName: player.playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.black)
                        .offset(x: player.playing ? 0 : 1.5)
                }
                .shadow(color: .black.opacity(0.28), radius: 12, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Button { player.skip(by: 15) } label: {
                icon("goforward.15", on: false, size: 21)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Button { toggleRepeat() } label: {
                icon(player.repeatMode == 1 ? "repeat.1" : "repeat",
                     on: player.repeatMode == 1)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }

    private func icon(_ name: String, on: Bool, size: CGFloat = 17) -> some View {
        Image(systemName: name)
            .font(.system(size: size, weight: .medium))
            .foregroundColor(on ? T.accent : Color.white.opacity(0.72))
            .frame(width: 46, height: 44)
            .contentShape(Rectangle())
    }

    private var toolRow: some View {
        HStack(spacing: 0) {
            tool("textformat.size", "歌词") {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) { player.showLyricSettings = true }
        }
            tool("speedometer", "倍速") { showSpeed = true }
            tool("moon.zzz", "定时") { showTimer = true }
            tool("waveform", Player.qualityLabel(store.quality)) { player.cycleQuality() }
            tool("list.bullet", "队列") { player.showQueue = true }
        }
    }

    private func tool(_ name: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: name)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(height: 20)
                Text(label)
                    .font(.system(size: 9.5))
                    .foregroundColor(.white.opacity(0.42))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 面板

    private var moreSheet: some View {
        NavigationStack {
            List {
                if let s = song {
                    Section("播放") {
                        Button { player.playNext([s]); showMore = false } label: {
                            Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                        }
                        Button { player.enqueue([s]); showMore = false } label: {
                            Label("加到队列", systemImage: "text.badge.plus")
                        }
                        Button { player.showRelated = true; showMore = false } label: {
                            Label("歌曲相关 / AI 推荐", systemImage: "sparkles")
                        }
                        Button { player.showComments = true; showMore = false } label: {
                            Label("查看评论", systemImage: "bubble.left.and.bubble.right")
                        }
                    }
                    Section("文件") {
                        Button { DL.shared.download(s) } label: {
                            Label("下载到本地", systemImage: "arrow.down.circle")
                        }
                        Button { UIPasteboard.general.string = "\(s.name) - \(s.singer)" } label: {
                            Label("复制歌名", systemImage: "doc.on.doc")
                        }
                        if let url = s.shareURL {
                            ShareLink(item: url,
                                      subject: Text(s.name),
                                      message: Text("\(s.name) - \(s.singer) · 来自青岑音乐")) {
                                Label("分享到…", systemImage: "square.and.arrow.up")
                            }
                            Button {
                                UIPasteboard.general.string = url.absoluteString
                            } label: {
                                Label("复制分享链接", systemImage: "link")
                            }
                        }
                    }
                }
                Section("界面") {
                    Toggle(isOn: $vinyl) {
                        Label("黑胶唱片", systemImage: "opticaldisc")
                    }
                    Button {
                        if let img = makePoster() {
                            showMore = false
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                posterItem = PosterItem(image: img)
                            }
                        }
                    } label: {
                        Label("歌词海报", systemImage: "photo.on.rectangle.angled")
                    }
                }
                Section("播放设置") {
                    Button { showMore = false; showSpeed = true } label: {
                        Label("倍速 · \(speedText(store.playbackSpeed))", systemImage: "speedometer")
                    }
                    Button { showMore = false; showTimer = true } label: {
                        Label("定时关闭", systemImage: "moon.zzz")
                    }
                    Button { player.cycleQuality() } label: {
                        Label("音质 · \(Player.qualityLabel(store.quality))", systemImage: "waveform")
                    }
                }
            }
            .navigationTitle("更多")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { showMore = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var timerSheet: some View {
        NavigationStack {
            List {
                if player.sleepTimerEnd != nil {
                    Button(role: .destructive) {
                        player.cancelSleepTimer()
                        showTimer = false
                    } label: {
                        Text("关闭定时（剩余 \(player.sleepTimerText)）")
                    }
                }
                ForEach([15, 30, 45, 60, 90], id: \.self) { m in
                    Button("\(m) 分钟后暂停") {
                        player.setSleepTimer(minutes: m)
                        showTimer = false
                    }
                }
            }
            .navigationTitle("定时关闭")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { showTimer = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var speedSheet: some View {
        NavigationStack {
            List {
                ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { s in
                    Button {
                        player.setSpeed(s)
                        showSpeed = false
                    } label: {
                        HStack {
                            Text(speedText(s))
                            Spacer()
                            if abs(store.playbackSpeed - s) < 0.01 {
                                Image(systemName: "checkmark").foregroundColor(T.accent)
                            }
                        }
                    }
                }
            }
            .navigationTitle("播放倍速")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { showSpeed = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: 小工具

    private func close() {
        player.showQueue = false
        player.showLyricSettings = false
        if let onClose { onClose() } else { player.showFull = false }
    }

    private func toggleShuffle() {
        player.setRepeat(player.repeatMode == 2 ? 0 : 2)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func toggleRepeat() {
        player.setRepeat(player.repeatMode == 1 ? 0 : 1)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func mmss(_ s: Int) -> String {
        let v = max(s, 0)
        return String(format: "%d:%02d", v / 60, v % 60)
    }

    private func speedText(_ s: Double) -> String {
        if abs(s - s.rounded()) < 0.01 { return String(format: "%.0f×", s) }
        return String(format: "%.2f×", s).replacingOccurrences(of: "0×", with: "×")
    }

    // MARK: 封面

    private func loadArt() {
        guard let s = song else { return }
        guard s.hash != artKey else { return }
        artKey = s.hash
        if s.cover.hasPrefix("/"), let img = UIImage(contentsOfFile: s.cover) {
            art = img
            tintTop = Self.averageColor(img)
            return
        }
        let big = coverBig(s.cover, size: "1080")
        guard big.hasPrefix("http"), let u = URL(string: big) else { return }
        URLSession.shared.dataTask(with: u) { data, _, _ in
            guard let data = data, let img = UIImage(data: data) else { return }
            let tint = Self.averageColor(img)
            DispatchQueue.main.async {
                self.art = img
                self.tintTop = tint
            }
        }.resume()
    }

    private static func averageColor(_ img: UIImage) -> Color {
        guard let cg = img.cgImage else { return Color(hex: 0x343B45) }
        var px = [UInt8](repeating: 0, count: 4)
        px.withUnsafeMutableBytes { buf in
            guard let base = buf.baseAddress,
                  let ctx = CGContext(data: base, width: 1, height: 1,
                                      bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let k = 0.78
        return Color(red: Double(px[0]) / 255 * k,
                     green: Double(px[1]) / 255 * k,
                     blue: Double(px[2]) / 255 * k)
    }
}

// MARK: - 歌词海报

/// 分享图用的包装（sheet(item:) 需要 Identifiable）
struct PosterItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// 系统分享面板
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// 歌词海报：模糊封面打底 + 几句歌词 + 歌名署名
struct LyricPosterView: View {
    let art: UIImage?
    let name: String
    let singer: String
    let lines: [(String, Bool)]

    var body: some View {
        ZStack {
            Color(hex: 0x0E1013)
            if let img = art {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 360, height: 480)
                    .clipped()
                    .blur(radius: 30)
                    .opacity(0.62)
            }
            LinearGradient(colors: [Color.black.opacity(0.12), Color.black.opacity(0.72)],
                           startPoint: .top, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 14) {
                Spacer(minLength: 0)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, item in
                    Text(item.0)
                        .font(.system(size: item.1 ? 21 : 16, weight: item.1 ? .semibold : .regular))
                        .foregroundColor(item.1 ? Color.white : Color.white.opacity(0.5))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    if let img = art {
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 38, height: 38)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(singer)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("青岑音乐")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.45))
                }
            }
            .padding(26)
        }
        .frame(width: 360, height: 480)
    }
}

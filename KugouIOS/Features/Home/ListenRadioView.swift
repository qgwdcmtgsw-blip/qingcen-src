import SwiftUI

/// 免费听：红心 Radio / 小众 Radio / 各种场景电台
/// 红心与小众一次只给 5 首，播到最后一首会自动 action=play 续一批；
/// 场景走 /ai/free/scene/song，服务端按游标推进，放完了兜底回红心。
struct ListenRadioView: View {
    @EnvironmentObject var player: Player

    @State private var scenes: [AiScene] = []
    @State private var pick: Pick = .heart
    @State private var songs: [Song] = []
    @State private var loading = false
    @State private var curMark = ""
    @State private var endReached = false

    enum Pick: Hashable {
        case heart
        case niche
        case scene(AiScene)
    }

    private var title: String {
        switch pick {
        case .heart: return "红心 Radio"
        case .niche: return "小众 Radio"
        case .scene(let s): return s.name
        }
    }

    private var subtitle: String {
        switch pick {
        case .heart: return "按你红心的口味连着放，5 首一批，播完自动续"
        case .niche: return "更冷门的那一挂，5 首一批，播完自动续"
        case .scene(let s): return "「\(s.name)」场景歌单，放完接着推"
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                chips
                listCard
            }
            .padding(.top, 8)
            .padding(.bottom, 150)
        }
        .background(T.bg.ignoresSafeArea())
        .kNav("免费听电台")
        .onAppear {
            if scenes.isEmpty { loadScenes() }
            if songs.isEmpty { load(pick) }
        }
        // 列表行是 SongRow 自己起播的（它会清掉 refill），这里在换歌时补回来
        .onChange(of: player.current) { cur in
            guard let cur = cur, songs.contains(where: { $0.hash == cur.hash }) else { return }
            setupRefill()
        }
    }

    // MARK: 顶部

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundColor(T.text)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(T.dim)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button {
                    refresh()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .bold))
                        Text("换一批")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(T.accentDeep)
                    .padding(.horizontal, 11)
                    .frame(height: 30)
                    .background(T.accentSoft, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(loading)
            }

            HStack(spacing: 10) {
                Button {
                    play(from: 0)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill").font(.system(size: 12, weight: .bold))
                        Text("开始播放").font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(T.brandGradient, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(songs.isEmpty)
                .opacity(songs.isEmpty ? 0.45 : 1)

                Text(loading ? "加载中…" : "\(songs.count) 首待播")
                    .font(.system(size: 11))
                    .foregroundColor(T.sub)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: 电台选择

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: "红心 Radio", icon: "heart.fill", on: pick == .heart) {
                    switchTo(.heart)
                }
                chip(title: "小众 Radio", icon: "sparkles", on: pick == .niche) {
                    switchTo(.niche)
                }
                ForEach(scenes.filter { $0.tagid > 0 }) { s in
                    chip(title: s.name, icon: "square.stack.3d.up.fill",
                         on: pick == .scene(s)) {
                        switchTo(.scene(s))
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func chip(title: String, icon: String, on: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 10, weight: .bold))
                Text(title).font(.system(size: 12.5, weight: on ? .semibold : .regular))
            }
            .foregroundColor(on ? .white : T.text)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(on ? T.accent : T.fill, in: Capsule())
            .overlay(Capsule().stroke(on ? Color.clear : T.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: 列表

    private var listCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            if songs.isEmpty {
                Hint(text: loading ? "加载中…" : "没拉到歌，登录后再试，或换个电台")
            } else {
                ForEach(Array(songs.enumerated()), id: \.element.id) { i, s in
                    SongRow(song: s, index: i, songs: songs, source: title, large: true)
                    .padding(.horizontal, 16)
                }
                Text("播到这批的最后一首会自动续下一批，不会循环前面那几首")
                    .font(.system(size: 11))
                    .foregroundColor(T.sub)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
            }
        }
        .padding(.top, 4)
        .background(T.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(T.line, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    // MARK: 数据

    private func loadScenes() {
        Api.shared.aiScenes { scenes = $0 }
    }

    private func switchTo(_ p: Pick) {
        guard p != pick else { return }
        pick = p
        songs = []
        load(p)
    }

    private func load(_ p: Pick) {
        loading = true
        switch p {
        case .heart, .niche:
            Api.shared.aiRadioSongs(mode: p == .heart ? "normal" : "small") { list, mark in
                songs = list
                curMark = mark
                endReached = false
                loading = false
            }
        case .scene(let s):
            Api.shared.aiSceneSongs(tagid: s.tagid, pagesize: 6) { list, end in
                songs = list
                endReached = end
                loading = false
            }
        }
    }

    /// 换一批：Radio 用 action=play 让服务端推进一批，场景再拉一轮游标
    private func refresh() {
        guard !loading else { return }
        loading = true
        switch pick {
        case .heart, .niche:
            Api.shared.aiRadioSongs(mode: pick == .niche ? "small" : "normal",
                                    action: "play",
                                    last: songs.last,
                                    playtime: 0,
                                    remain: 0,
                                    curMark: curMark) { list, mark in
                loading = false
                if list.isEmpty { return }
                songs = list
                curMark = mark
            }
        case .scene(let s):
            Api.shared.aiSceneSongs(tagid: s.tagid, pagesize: 6) { list, end in
                loading = false
                endReached = end
                if list.isEmpty {
                    // 场景放完了就回红心
                    switchTo(.heart)
                    return
                }
                songs = list
            }
        }
    }

    private func play(from i: Int) {
        guard !songs.isEmpty else { return }
        player.play(songs, at: i, from: title)
        setupRefill()
    }

    private func setupRefill() {
        switch pick {
        case .heart, .niche:
            setupRadioRefill()
        case .scene(let s):
            setupSceneRefill(s)
        }
    }

    private func setupRadioRefill() {
        let mode = pick == .niche ? "small" : "normal"
        player.refill = { done in
            Api.shared.aiRadioSongs(mode: mode,
                                    action: "play",
                                    last: Player.shared.current,
                                    playtime: Player.shared.currentTime,
                                    remain: 0) { list, _ in
                done(list)
            }
        }
    }

    private func setupSceneRefill(_ s: AiScene) {
        player.refill = { done in
            Api.shared.aiSceneSongs(tagid: s.tagid, pagesize: 6) { list, _ in
                if !list.isEmpty {
                    done(list)
                    return
                }
                // 场景没歌了就接红心，别让队列断掉
                Api.shared.aiRadioSongs(mode: "normal",
                                        action: "play",
                                        last: Player.shared.current,
                                        playtime: Player.shared.currentTime,
                                        remain: 0) { more, _ in
                    done(more)
                }
            }
        }
    }
}

import SwiftUI

// MARK: - 听歌排行 /user/listen

/// 我的听歌排行：本周 / 累计次数 + 歌曲列表（按播放次数排序）
struct ListeningRankView: View {
    @EnvironmentObject var player: Player

    @State private var songs: [Song] = []
    @State private var week = 0
    @State private var total = 0
    @State private var loading = true

    var body: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                header
                if songs.isEmpty {
                    Hint(text: loading ? "加载中…" : "还没有听歌记录，登录后听几首再看")
                } else {
                    ForEach(Array(songs.enumerated()), id: \.element.id) { i, s in
                        SongRow(song: s, index: i, songs: songs, source: "听歌排行", large: true)
                            .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.bottom, 140)
        }
        .background(T.bg.ignoresSafeArea())
        .kNav("听歌排行")
        .onAppear {
            guard songs.isEmpty else { return }
            Api.shared.listenRank { list, w, t in
                songs = list
                week = w
                total = t
                loading = false
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                statCard(title: "本周", value: "\(week)", unit: "次")
                statCard(title: "累计", value: "\(total)", unit: "次")
            }
            HStack(spacing: 8) {
                Text("按你这些天听得最多的排")
                    .font(.system(size: 11))
                    .foregroundColor(T.dim)
                Spacer(minLength: 0)
                Button {
                    guard !songs.isEmpty else { return }
                    player.play(songs, at: 0, from: "听歌排行")
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "play.fill").font(.system(size: 11, weight: .bold))
                        Text("播放全部").font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(T.brandGradient, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(songs.isEmpty)
                .opacity(songs.isEmpty ? 0.45 : 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func statCard(title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(T.sub)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(T.text)
                Text(unit)
                    .font(.system(size: 11))
                    .foregroundColor(T.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(T.line, lineWidth: 1))
    }
}

// MARK: - 云盘 /user/cloud

/// 云盘：列表来自 /user/cloud，点一首先用 /user/cloud/url 换直链再播
struct CloudView: View {
    @EnvironmentObject var player: Player

    @State private var songs: [Song] = []
    @State private var loading = true
    @State private var resolving = ""

    var body: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                header
                if songs.isEmpty {
                    Hint(text: loading ? "加载中…" : "云盘空的，或者还没登录")
                } else {
                    ForEach(Array(songs.enumerated()), id: \.element.id) { i, s in
                        row(s, index: i)
                    }
                }
            }
            .padding(.bottom, 140)
        }
        .background(T.bg.ignoresSafeArea())
        .kNav("云盘")
        .onAppear {
            guard songs.isEmpty else { return }
            Api.shared.cloudSongs { list in
                songs = list
                loading = false
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(songs.count) 首 · 存在酷狗云盘里的歌")
                .font(.system(size: 12))
                .foregroundColor(T.dim)
            if !resolving.isEmpty {
                Text("正在取播放地址…")
                    .font(.system(size: 11))
                    .foregroundColor(T.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private func row(_ s: Song, index: Int) -> some View {
        Button {
            guard resolving.isEmpty else { return }
            resolving = s.hash
            Api.shared.cloudURL(hash: s.hash) { url in
                resolving = ""
                guard let url = url else { return }
                player.playDirect(s, url: url, from: "云盘")
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: T.r.thumb, style: .continuous).fill(T.fill)
                    Image(systemName: "cloud.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(T.sub)
                }
                .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 3) {
                    Text(s.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(player.current?.hash == s.hash ? T.accent : T.text)
                        .lineLimit(1)
                    Text(s.singer.isEmpty ? "未知歌手" : s.singer)
                        .font(.system(size: 12))
                        .foregroundColor(T.dim)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if resolving == s.hash {
                    ProgressView().scaleEffect(0.8)
                } else {
                    Image(systemName: "play.circle")
                        .font(.system(size: 20))
                        .foregroundColor(T.sub)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

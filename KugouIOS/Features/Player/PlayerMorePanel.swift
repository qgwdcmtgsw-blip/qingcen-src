import SwiftUI

/// 播放页「更多」面板里的一格
struct MoreAction: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    var on: Bool = false
    let run: () -> Void
}

/// 面板底部的一颗胶囊
struct MorePill: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let run: () -> Void
}

/// 自绘的「更多」面板（经典版与概念版共用，不用系统 List / Menu）
struct PlayerMorePanel: View {
    let song: Song?
    let actions: [MoreAction]
    let pills: [MorePill]
    let onClose: () -> Void

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.18))
                .frame(width: 36, height: 4)
                .padding(.top, 10)

            HStack(spacing: 12) {
                KCover(url: song?.cover ?? "", size: 42, radius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text(song?.name ?? "还没在放歌")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(song?.singer ?? "—")
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.5))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)

            LazyVGrid(columns: cols, spacing: 14) {
                ForEach(actions) { a in
                    Button(action: a.run) {
                        VStack(spacing: 7) {
                            Image(systemName: a.icon)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(a.on ? T.accent : Color.white.opacity(0.9))
                                .frame(width: 54, height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Color.white.opacity(a.on ? 0.12 : 0.07))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(a.on ? T.accent.opacity(0.5) : Color.white.opacity(0.07),
                                                      lineWidth: 0.6)
                                )
                            Text(a.title)
                                .font(.system(size: 10.5))
                                .foregroundColor(.white.opacity(0.62))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)

            if !pills.isEmpty {
                HStack(spacing: 8) {
                    ForEach(pills) { p in
                        Button(action: p.run) {
                            HStack(spacing: 5) {
                                Image(systemName: p.icon).font(.system(size: 11, weight: .medium))
                                Text(p.title).font(.system(size: 11.5, weight: .medium))
                            }
                            .foregroundColor(.white.opacity(0.78))
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(Capsule().fill(Color.white.opacity(0.07)))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.07), lineWidth: 0.6))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 20)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(colors: [Color(hex: 0x1B1F27), Color(hex: 0x0E1116)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .presentationDetents([.height(430)])
        .presentationDragIndicator(.hidden)
    }
}

/// 歌词海报渲染（两个播放页共用）
enum LyricPoster {
    /// 把当前这几句歌词画成一张分享图，可带二维码
    static func make(art: UIImage?, song: Song, lines: [(String, Bool)], qr: UIImage?) -> UIImage? {
        let view = LyricPosterView(art: art, name: song.name, singer: song.singer, lines: lines, qr: qr)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage
    }

    /// 取当前这几句歌词：高亮句 + 上下各一句
    static func currentLines(song: Song, lyric: [LyricLine], time: Double) -> [(String, Bool)] {
        var out: [(String, Bool)] = []
        guard !lyric.isEmpty else { return [(song.name, true)] }
        let idx = lyric.lastIndex { $0.time <= time } ?? -1
        let start = max(0, min(idx, lyric.count) - 1)
        let end = min(lyric.count, start + 4)
        if start < end {
            for i in start..<end {
                let t = lyric[i].text.trimmingCharacters(in: .whitespaces)
                if t.isEmpty { continue }
                out.append((t, i == idx))
            }
        }
        return out.isEmpty ? [(song.name, true)] : out
    }
}

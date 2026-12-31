import SwiftUI

// MARK: - MV 专属页

struct MvHomeView: View {
    @State private var keyword = ""
    @State private var currentTitle = "热门 MV"
    @State private var hot: [String] = []
    @State private var mvs: [MvItem] = []
    @State private var loading = true
    @State private var failed = false
    @State private var started = false
    @FocusState private var focused: Bool

    private let cols = [GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                hero
                searchBar
                if !hot.isEmpty { hotRow }
                resultHead
                content
            }
            .padding(.top, 10)
            .padding(.bottom, 156)
        }
        .background(T.bg.ignoresSafeArea())
        .kNav("MV")
        .onAppear { loadInitial() }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            if let first = mvs.first, !first.cover.isEmpty {
                KCover(url: first.cover, radius: 20)
                    .frame(maxWidth: .infinity)
                    .frame(height: 174)
                    .clipped()
                    .overlay(Color.black.opacity(0.32))
            } else {
                LinearGradient(colors: [T.accentDeep, Color(hex: 0x1C2530)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }

            LinearGradient(colors: [Color.black.opacity(0.05), Color.black.opacity(0.72)],
                           startPoint: .top, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("MUSIC VIDEO")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                }
                .foregroundColor(.white.opacity(0.86))
                Text("MV")
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundColor(.white)
                Text("官方 MV · 现场 · 翻唱，点开直接播")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.82))
                    .lineLimit(1)
            }
            .padding(16)
        }
        .frame(height: 174)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 16)
    }

    private var searchBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(T.sub)
            TextField("搜 MV、歌手或歌名", text: $keyword)
                .font(.system(size: 14))
                .foregroundColor(T.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .onSubmit { run(keyword) }
            if !keyword.isEmpty {
                Button { keyword = ""; focused = false } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(T.sub)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(T.fill, in: Capsule())
        .padding(.horizontal, 16)
    }

    private var hotRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(hot.prefix(10), id: \.self) { word in
                    let on = keyword == word
                    Button {
                        keyword = word
                        run(word)
                    } label: {
                        Text(word)
                            .font(.system(size: 12.5, weight: on ? .semibold : .regular))
                            .foregroundColor(on ? .white : T.text)
                            .lineLimit(1)
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .background(on ? T.accent : T.fill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var resultHead: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(currentTitle)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(T.text)
            Spacer(minLength: 0)
            if !mvs.isEmpty {
                Text("\(mvs.count) 个")
                    .font(.system(size: 11))
                    .foregroundColor(T.sub)
            }
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private var content: some View {
        if loading && mvs.isEmpty {
            HStack(spacing: 9) {
                ProgressView()
                Text("正在找 MV…")
                    .font(.system(size: 12))
                    .foregroundColor(T.sub)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 26)
        } else if mvs.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: failed ? "wifi.slash" : "play.rectangle")
                    .font(.system(size: 26, weight: .light))
                    .foregroundColor(T.sub)
                Text(failed ? "没拉到 MV，检查网络后重试" : "换个关键词试试")
                    .font(.system(size: 12))
                    .foregroundColor(T.dim)
                if failed {
                    Button("重试") { run(keyword.isEmpty ? currentTitle : keyword) }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(T.accent)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 34)
        } else {
            LazyVGrid(columns: cols, alignment: .leading, spacing: 18) {
                ForEach(mvs) { mv in
                    NavigationLink(destination: MvView(mv: mv)) {
                        MvCard(mv: mv)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func loadInitial() {
        guard !started else { return }
        started = true
        Api.shared.hotWords { words in
            hot = Array(words.prefix(10))
            run(words.first ?? "周杰伦")
        }
    }

    private func run(_ raw: String) {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        focused = false
        keyword = q
        currentTitle = q
        loading = true
        failed = false
        Api.shared.searchMvs(q) { list in
            loading = false
            if list.isEmpty {
                failed = true
                mvs = []
            } else {
                mvs = list
                currentTitle = q
            }
        }
    }
}

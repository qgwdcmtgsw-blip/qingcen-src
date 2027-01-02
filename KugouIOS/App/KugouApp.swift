import SwiftUI
import UIKit
import Nuke
import SwiftUIIntrospect

@main
struct KugouApp: App {
    @StateObject private var store = Store.shared
    @StateObject private var player = Player.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 先恢复用户导入的歌词字体，保证首屏歌词/设置面板能立即使用
        _ = FontLibrary.shared
        // 存活上报：让后台能看到在线设备、App 版本、系统版本与地区
        Presence.start()
        // 封面图缓存：后台播放时系统对内存更敏感，内存缓存压到 120 张 / 60MB
        ImageCache.shared.countLimit = 120
        ImageCache.shared.costLimit = 60 * 1024 * 1024
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil, queue: .main
        ) { _ in
            ImageCache.shared.removeAll()
            Player.shared.trimMemory()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(player)
                // 锁屏 / 控制中心点回来（或被系统从后台拉起）时重新接管音频会话，
                // 否则会话被降级后锁屏卡片会停在旧状态、再点也唤不回
                .onChange(of: scenePhase) { phase in
                    if phase == .active || phase == .background { Player.shared.awaken() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var player: Player
    @State private var tab = 0
    @State private var showLogin = false
    @State private var signHint: String?
    @State private var showSignHint = false
    @Environment(\.colorScheme) private var colorScheme

    /// 分享页跳进来：有 hash 就直接播这首，队列里已有就复用
    private func openShared(hash: String, url: URL) {
        if let s = player.queueSongs.first(where: { $0.hash == hash }) {
            player.play([s], at: 0, from: "分享")
            player.showFull = true
            return
        }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func q(_ k: String) -> String {
            items.first { $0.name == k }?.value?.trimmingCharacters(in: .whitespaces) ?? ""
        }
        let name = q("n").isEmpty ? "分享的歌曲" : q("n")
        let song = Song(hash: hash, name: name, singer: q("s"), album: "",
                        duration: 0, cover: q("c"), albumAudioId: "", albumId: "")
        player.play([song], at: 0, from: "分享")
        player.showFull = true
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $tab) {
                HomeView(onTab: { tab = $0 })
                    .tabItem { Label("推荐", systemImage: "square.grid.2x2.fill") }
                    .tag(0)
                RankView()
                    .tabItem { Label("排行", systemImage: "chart.bar.fill") }
                    .tag(1)
                SearchView(onTab: { tab = $0 })
                    .tabItem { Label("搜索", systemImage: "magnifyingglass") }
                    .tag(2)
                MineView(onLogin: { showLogin = true }, onTab: { tab = $0 })
                    .tabItem { Label("我的", systemImage: "person.fill") }
                    .tag(3)
            }
            .accentColor(T.accent)
            // 去掉 tab bar 顶部那条系统灰线：深色下很显眼，也和悬浮迷你条打架
            .introspect(.tabView, on: .iOS(.v16, .v17, .v18, .v26)) { controller in
                let appearance = UITabBarAppearance()
                appearance.configureWithDefaultBackground()
                appearance.shadowColor = .clear
                controller.tabBar.standardAppearance = appearance
                controller.tabBar.scrollEdgeAppearance = appearance
            }
            .sheet(isPresented: $showLogin) { LoginView() }

            if player.current != nil && !player.miniBarHidden {
                MiniBar()
                    .padding(.horizontal, 10)
                    .padding(.bottom, 66)
                    // 播放页展开时，迷你条往下缩走，视觉上"变大成整页"
                    .scaleEffect(player.showFull ? 0.92 : 1, anchor: .bottom)
                    .opacity(player.showFull ? 0 : 1)
                    .allowsHitTesting(!player.showFull)
                    .transition(.opacity)
            }

            // 播放页改成同一窗口内的浮层：只有这样才能做展开动画，
            // fullScreenCover 是独立 presentation，动效和几何都连不起来。
            if player.showFull {
                Group {
                    if store.playerStyle == "primuse" {
                        PlayerPrimuseView(onClose: {
                            player.showQueue = false
                            player.showLyricSettings = false
                            player.showComments = false
                            player.showFull = false
                        })
                    } else {
                        PlayerView(onClose: {
                            // 收起前把浮层状态清干净，下次打开不会带着上次的面板
                            player.showQueue = false
                            player.showLyricSettings = false
                            player.showComments = false
                            player.showFull = false
                        })
                    }
                }
                    .zIndex(30)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.92, anchor: .bottom).combined(with: .opacity),
                        removal: .scale(scale: 0.96, anchor: .bottom).combined(with: .opacity)
                    ))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: player.showFull)
        // 跟随系统时，系统外观一变就刷新缓存的亮 / 暗，视图里不再直接读界面特征
        .onChange(of: colorScheme) { _ in AppTheme.refresh() }
        .sheet(isPresented: $player.showLyricSettings) {
            LyricSettingsPanel()
                // 播放页整页是深色，sheet 会继承过去；这里按 App 主题自己定
                .preferredColorScheme(AppTheme.isLight ? .light : .dark)
        }
        .onChange(of: store.theme) { _ in AppTheme.refresh() }
        // 播放页是深色打底，状态栏要跟着转深色，否则白字压在封面上看不见
        .preferredColorScheme(player.showFull
                             ? ColorScheme.dark
                             : (store.theme == "dark" ? .dark : (store.theme == "light" ? .light : nil)))
        .onAppear {
            AppTheme.refresh()
            if !store.loggedIn { showLogin = true }
            // 重签后 Bundle ID 和描述文件 App ID 不一致时，锁屏卡片唤不回 App，先提示
            if signHint == nil, let hint = SigningCheck.bundleIDMismatchHint() {
                signHint = hint
                showSignHint = true
            }
        }
        .alert("锁屏唤回可能失效", isPresented: $showSignHint) {
            Button("知道了", role: .cancel) { showSignHint = false }
        } message: {
            Text(signHint ?? "")
        }
        // 锁屏 / 灵动岛 / 小组件统一用 kugemusic://song/<hash> 唤回本 App，
        // 回到前台后直接展开播放页
        .onOpenURL { url in
            guard url.scheme == "kugemusic" else { return }
            if player.current != nil { player.showFull = true }
            guard url.host == "song" else { return }
            let hash = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !hash.isEmpty { openShared(hash: hash, url: url) }
        }
    }
}

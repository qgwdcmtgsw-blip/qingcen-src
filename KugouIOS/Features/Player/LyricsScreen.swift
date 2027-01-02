import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import NukeUI
import SwiftUIIntrospect

// MARK: - 第二屏：全屏歌词（苹果音乐观感：单列大字号，中心行加粗提亮，上下行按距离淡出缩小）

struct PlayerLyricPage: View {
    @ObservedObject var player = Player.shared
    @ObservedObject var clock = Player.shared.clock
    @ObservedObject var store = Store.shared
    @ObservedObject var style = LyricStyle.shared
    /// 新播放页自己有页头，复用歌词时把旧的标题行藏掉
    var showsHeader = true

    /// 提前一点点切行，抵消滚动弹簧的启动延迟；逐字歌词更紧凑。
    private var lookahead: Double {
        player.lyric.contains { !($0.chars?.isEmpty ?? true) } ? 0.10 : 0.25
    }

    private var cur: Int {
        player.lyric.lastIndex { $0.time <= clock.rawTime + lookahead + LyricStyle.shared.offset } ?? -1
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsHeader { header }

            if player.lyric.isEmpty {
                Spacer()
                Hint(text: player.current == nil ? "还没在放歌" : "这首歌暂时没有歌词")
                Spacer()
            } else {
                LyricScrollUIKit(
                    lines: player.lyric,
                    cur: cur,
                    time: clock.rawTime + LyricStyle.shared.offset,
                    style: style,
                    onPick: { idx in
                        guard idx >= 0, idx < player.lyric.count else { return }
                        player.seekTo(sec: player.lyric[idx].time)
                    },
                    onPlay: { idx in
                        guard idx >= 0, idx < player.lyric.count else { return }
                        player.seekTo(sec: player.lyric[idx].time)
                        if !player.playing { player.toggle() }
                    }
                )
                // 上下两端渐隐：行淡出画面时不会硬切
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.00),
                            .init(color: .black, location: 0.10),
                            .init(color: .black, location: 0.90),
                            .init(color: .clear, location: 1.00),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
    }

    /// 苹果音乐式页头：曲名一行，下面是「歌手 · 音质」，不放多余胶囊
    private var header: some View {
        VStack(spacing: 3) {
            Text(player.current?.name ?? "青岑音乐")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(2)
                .multilineTextAlignment(.center)
            HStack(spacing: 5) {
                Text(player.current?.singer ?? "")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.45))
                    .lineLimit(1)
                Text("·")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.28))
                Button { player.cycleQuality() } label: {
                    Text(Player.qualityLabel(store.quality))
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }
}

/// 苹果音乐风格歌词：每行一个 UILabel，按与当前行的距离缩放淡出，切行走弹簧动画
private struct LyricScrollUIKit: UIViewRepresentable {
    let lines: [LyricLine]
    let cur: Int
    let time: Double
    let style: LyricStyle
    let onPick: (Int) -> Void
    let onPlay: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, onPlay: onPlay)
    }

    func makeUIView(context: Context) -> UIScrollView {
        let sv = UIScrollView()
        sv.delegate = context.coordinator
        sv.showsVerticalScrollIndicator = false
        sv.alwaysBounceVertical = true
        sv.contentInsetAdjustmentBehavior = .never
        sv.backgroundColor = .clear
        sv.decelerationRate = .fast

        let c = context.coordinator
        c.scrollView = sv
        c.style = style
        c.lines = lines
        c.cur = cur
        c.rawTime = time
        let bar = BrowseTimelineView(frame: CGRect(x: 0, y: 0, width: 0, height: 44))
        bar.isHidden = true
        bar.alpha = 0
        bar.controlsOnLeft = style.alignIndex == 2
        bar.onPlay = { [weak c] in c?.playFromBrowsed() }
        sv.addSubview(bar)
        c.timelineView = bar
        c.rebuildRows()
        c.follow(cur, animated: false)
        return sv
    }

    func updateUIView(_ sv: UIScrollView, context: Context) {
        let c = context.coordinator
        c.onPick = onPick
        c.onPlay = onPlay
        c.rawTime = time

        let sig = "\(lines.count)-\(lines.first?.time ?? -1)-\(lines.last?.time ?? -1)"
        let needRebuild = c.rowViews.isEmpty || c.rowHeights.isEmpty
            || sig != c.linesSig || c.sig(style) != c.styleSig
        c.style = style

        if needRebuild {
            c.lines = lines
            c.cur = cur
            c.rebuildRows()
            c.followCur = -1
            c.follow(cur, animated: false)
            return
        }
        // 首帧或旋转后宽度变了，重新排一遍
        if c.lastWidth != sv.bounds.width, sv.bounds.width > 0 {
            c.layoutRows()
        }
        if c.cur != cur {
            c.cur = cur
            c.refreshRows(animated: true)
        }
        c.refreshInterludes(animated: true)
        // 手动浏览期间不跟随；行索引真变了才滚动
        if !c.paused, cur >= 0, cur < c.lines.count, cur != c.followCur {
            c.followCur = cur
            c.follow(cur, animated: true)
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var scrollView: UIScrollView?
        var lines: [LyricLine] = []
        var cur: Int = -1
        var rawTime: Double = 0
        var onPick: (Int) -> Void = { _ in }
        /// 标尺上的播放键：跳到某句并开始播放
        var onPlay: (Int) -> Void = { _ in }
        var style: LyricStyle

        var linesSig = ""
        var styleSig = ""

        /// 手动浏览中暂停跟随，停手 5 秒后自行恢复
        var paused = false
        var dragging = false
        var followCur = -1
        var idleWork: DispatchWorkItem?

        var rowViews: [UIView] = []
        var labels: [UILabel] = []
        var interludeRow: UIView?
        var interludeDots: [UIView] = []
        private var activeInterlude: InterludeWindow?
        var dotLink: CADisplayLink?
        var rowHeights: [CGFloat] = []
        var rowOffsets: [CGFloat] = []
        /// 上一次排版时的宽度，用来识别首帧与旋转
        var lastWidth: CGFloat = 0
        /// 当前内容总高度（含间奏行占用的额外间距）
        var contentH: CGFloat = 0
        /// 拖动歌词期间是否展示定位标尺
        var rulerVisible = false
        /// 拖动时停在定位线上的那一句（标尺读数与高亮都跟着它）
        var browsedIndex = -1
        var timelineView: BrowseTimelineView?

        /// 左右留白，苹果音乐歌词不贴边
        private let inset: CGFloat = 30
        /// 当前行停在屏幕上 46% 处，略高于正中
        private let anchorRatio: CGFloat = 0.46
        private let dotSize: CGFloat = 9
        private let dotGap: CGFloat = 7

        private struct InterludeWindow {
            let gap: Int
            let activation: Double
            let nextStart: Double
        }

        private var pad: CGFloat { (scrollView?.bounds.height ?? 320) * anchorRatio }
        private var spacing: CGFloat { CGFloat(style.lineSpacing) }

        init(onPick: @escaping (Int) -> Void, onPlay: @escaping (Int) -> Void) {
            self.onPick = onPick
            self.onPlay = onPlay
            self.style = LyricStyle.shared
        }

        func sig(_ s: LyricStyle) -> String {
            "\(s.fontSize)-\(s.lineSpacing)-\(s.alignIndex)-\(s.colorIndex)-\(s.fontID)-\(s.showInterludes)-\(s.showTimeRuler)"
        }

        private var alignment: NSTextAlignment {
            switch style.alignIndex {
            case 0: return .left
            case 2: return .right
            default: return .center
            }
        }

        private var dotGroupWidth: CGFloat {
            dotSize * 3 + dotGap * 2
        }

        private var interludeRowHeight: CGFloat {
            max(30, CGFloat(style.fontSize) * 1.15)
        }

        private var highlightColor: UIColor {
            let i = min(max(style.colorIndex, 0), LyricStyle.palette.count - 1)
            return UIColor(hex: LyricStyle.palette[i].hex)
        }

        // MARK: 构建行视图

        func rebuildRows() {
            rowViews.forEach { $0.removeFromSuperview() }
            interludeDots.forEach { $0.layer.removeAllAnimations() }
            interludeRow?.removeFromSuperview()
            rowViews.removeAll(); labels.removeAll()
            interludeRow = nil; interludeDots.removeAll()
            activeInterlude = nil
            stopDotsLink()
            rowHeights.removeAll(); rowOffsets.removeAll()
            if !style.showTimeRuler { rulerVisible = false }
            if !rulerVisible {
                browsedIndex = -1
                timelineView?.setVisible(false, animated: false)
            }
            guard let sv = scrollView else { return }

            for i in lines.indices {
                let row = UIView()
                row.tag = i
                row.backgroundColor = .clear
                row.addGestureRecognizer(
                    UITapGestureRecognizer(target: self, action: #selector(rowTapped(_:)))
                )

                let lab = UILabel()
                lab.numberOfLines = 0
                lab.lineBreakMode = .byWordWrapping
                lab.textAlignment = alignment
                lab.textColor = .white
                lab.text = lines[i].text
                row.addSubview(lab)

                sv.addSubview(row)
                rowViews.append(row)
                labels.append(lab)

            }

            if style.showInterludes {
                let dotRow = UIView()
                dotRow.backgroundColor = .clear
                dotRow.isUserInteractionEnabled = false
                dotRow.isHidden = true
                dotRow.alpha = 0
                for _ in 0..<3 {
                    let dot = UIView()
                    dot.backgroundColor = highlightColor
                    dot.layer.cornerRadius = dotSize / 2
                    dot.alpha = 0
                    dotRow.addSubview(dot)
                    interludeDots.append(dot)
                }
                sv.addSubview(dotRow)
                interludeRow = dotRow
            }

            if let bar = timelineView {
                sv.bringSubviewToFront(bar)
                bar.controlsOnLeft = style.alignIndex == 2
            }
            linesSig = "\(lines.count)-\(lines.first?.time ?? -1)-\(lines.last?.time ?? -1)"
            styleSig = sig(style)
            layoutRows()
            refreshRows(animated: false)
            refreshInterludes(animated: false)
            if rulerVisible {
                updateTimelineFrame()
                updateBrowsedLine()
                timelineView?.setVisible(true, animated: false)
            }
        }

        // MARK: 排版

        /// 用当前字号实测折行高度，保证长句换行也不会压到下一行
        private func measure(_ text: String, width: CGFloat) -> CGFloat {
            let lab = UILabel()
            lab.font = style.uiFont(size: CGFloat(style.fontSize), weight: .semibold)
            lab.numberOfLines = 0
            lab.lineBreakMode = .byWordWrapping
            lab.text = text
            let h = lab.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
            return max(ceil(h), ceil(CGFloat(style.fontSize) * 1.25))
        }

        func layoutRows() {
            guard let sv = scrollView, !rowViews.isEmpty, sv.bounds.width > 0 else { return }
            let width = sv.bounds.width
            let labelWidth = max(width - inset * 2, 80)
            rowHeights = lines.map { measure($0.text, width: labelWidth) }
            var y = pad
            rowOffsets = []
            if activeInterlude == nil { interludeRow?.isHidden = true }
            for i in lines.indices {
                rowOffsets.append(y)
                rowViews[i].frame = CGRect(x: 0, y: y, width: width, height: rowHeights[i])
                labels[i].frame = CGRect(x: inset, y: 0, width: labelWidth, height: rowHeights[i])
                y += rowHeights[i]

                if let active = activeInterlude, active.gap == i,
                   let dotRow = interludeRow, !interludeDots.isEmpty {
                    let rowH = interludeRowHeight
                    dotRow.frame = CGRect(x: 0, y: y + spacing * 0.30,
                                          width: width, height: rowH)
                    dotRow.isHidden = false
                    let startX: CGFloat
                    switch style.alignIndex {
                    case 0:
                        startX = inset
                    case 2:
                        startX = max(inset, width - inset - dotGroupWidth)
                    default:
                        startX = (width - dotGroupWidth) / 2
                    }
                    for (j, dot) in interludeDots.enumerated() {
                        dot.frame = CGRect(x: startX + CGFloat(j) * (dotSize + dotGap),
                                           y: (rowH - dotSize) / 2,
                                           width: dotSize, height: dotSize)
                    }
                    y += rowH + spacing * 0.70
                }
                y += spacing
            }
            contentH = max(0, y - spacing + pad)
            sv.contentSize = CGSize(width: width, height: contentH)
            lastWidth = width
            updateTimelineFrame()
        }

        // MARK: 样式

        func refreshRows(animated: Bool) {
            let base = CGFloat(style.fontSize)
            let idx = min(max(style.colorIndex, 0), LyricStyle.palette.count - 1)
            let hi = UIColor(hex: LyricStyle.palette[idx].hex)
            let align = alignment

            let apply = {
                // 拖动浏览时，定位线上的那句顶替当前行成为主角（标尺读的就是它的时间）
                let browsing = self.rulerVisible && self.browsedIndex >= 0 && self.browsedIndex < self.labels.count
                let focus = browsing ? self.browsedIndex : self.cur
                for i in self.labels.indices {
                    let lab = self.labels[i]
                    let d = focus < 0 ? 9 : abs(i - focus)
                    let interlude = self.activeInterlude != nil && !browsing
                    let active = (i == focus) && !interlude
                    let interludeLine = interlude && (i == self.cur)
                    // 越远离当前行越小越淡，苹果音乐的层次感就靠这个
                    let scale: CGFloat = active ? 1.0 : (d <= 1 ? 0.94 : (d == 2 ? 0.90 : 0.87))
                    let alpha: CGFloat
                    if active {
                        alpha = 1.0
                    } else if interludeLine {
                        // 间奏三点是独立一行，上一句退成“唱过的”状态，不再占着当前行高亮
                        alpha = 0.42
                    } else {
                        alpha = d <= 1 ? 0.55 : (d == 2 ? 0.36 : 0.22)
                    }

                    lab.font = self.style.uiFont(size: base, weight: active ? .semibold : .regular)
                    lab.textColor = active ? hi : .white
                    lab.textAlignment = align
                    lab.alpha = alpha

                    // 以中心缩放，再补一个位移，让左对齐时文字左边缘不动
                    var t = CGAffineTransform(scaleX: scale, y: scale)
                    let w = lab.bounds.width
                    switch self.style.alignIndex {
                    case 0: t.tx = -(1 - scale) * w / 2
                    case 2: t.tx = (1 - scale) * w / 2
                    default: break
                    }
                    lab.transform = t
                }
            }

            guard animated else { apply(); return }
            UIView.animate(
                withDuration: 0.45,
                delay: 0,
                usingSpringWithDamping: 0.88,
                initialSpringVelocity: 0.25,
                options: [.allowUserInteraction, .beginFromCurrentState],
                animations: apply
            )
        }

        // MARK: 间奏三点

        /// 普通 LRC 只有行首时间：按 Primuse 的做法先估 3.5 秒人声长度，
        /// 留出 12 秒以上空白才算间奏；KRC 有逐字/行时长时用真实人声结束点，门槛降到 4 秒。
        private func lineVocalsEnd(_ line: LyricLine) -> Double {
            if let chars = line.chars,
               let end = chars.map({ $0.offset + $0.duration }).max(), end > 0 {
                return line.time + end
            }
            if let duration = line.duration, duration > 0 {
                return line.time + duration
            }
            return line.time + 3.5
        }

        private func interludeLookahead(_ index: Int) -> Double {
            (lines.indices.contains(index) && !(lines[index].chars?.isEmpty ?? true)) ? 0.10 : 0.25
        }

        /// 显示时钟用插值时间，30Hz 刷新三点时不会一格一格跳。
        private func playbackTime() -> Double {
            let t = Player.shared.interpolatedTime()
            return t.isFinite ? t : rawTime
        }

        private func currentInterludeWindow() -> InterludeWindow? {
            guard style.showInterludes, cur >= 0, cur + 1 < lines.count else { return nil }
            let line = lines[cur]
            let nextStart = lines[cur + 1].time
            let vocalsEnd = lineVocalsEnd(line)
            let timed = !(line.chars?.isEmpty ?? true) || (line.duration ?? 0) > 0
            let minimumGap = timed ? 4.0 : 12.0
            let activationDelay = timed ? 0.6 : 6.0
            guard nextStart - vocalsEnd >= minimumGap else { return nil }
            let activation = vocalsEnd + activationDelay
            let target = playbackTime() + interludeLookahead(cur)
            guard target >= activation, target < nextStart else { return nil }
            return InterludeWindow(gap: cur, activation: activation, nextStart: nextStart)
        }

        func refreshInterludes(animated: Bool) {
            let window = currentInterludeWindow()
            let changed = window?.gap != activeInterlude?.gap
            if changed {
                activeInterlude = window
                layoutRows()
                refreshRows(animated: animated)
                if let row = interludeRow {
                    if window == nil {
                        row.isHidden = true
                        row.alpha = 0
                    } else {
                        row.isHidden = false
                        if animated {
                            row.alpha = 0
                            UIView.animate(withDuration: 0.22) { row.alpha = 1 }
                        } else {
                            row.alpha = 1
                        }
                    }
                }
                if let window = window {
                    startDotsLink()
                    if !paused, !dragging {
                        followInterlude(window.gap, animated: animated)
                    }
                } else {
                    stopDotsLink()
                    if !paused, !dragging {
                        follow(cur, animated: animated)
                    }
                }
            }
            applyInterludeDots()
        }

        private func applyInterludeDots() {
            guard let row = interludeRow else { return }
            guard let window = activeInterlude else {
                row.isHidden = true
                return
            }
            row.isHidden = false
            let target = playbackTime() + interludeLookahead(window.gap)
            let span = window.nextStart - window.activation
            let progress: Double
            if span > 0 {
                progress = min(max((target - window.activation) / span, 0), 1)
            } else {
                progress = target >= window.nextStart ? 1 : 0
            }
            let secondsUntilNext = max(window.nextStart - target, 0)
            let pulse = heartbeatScale(secondsUntilNextLine: secondsUntilNext)
            let p = progress * 3

            for (i, dot) in interludeDots.enumerated() {
                let level = min(max(p - Double(i), 0), 1)
                dot.backgroundColor = highlightColor
                dot.alpha = CGFloat(0.4 + 0.6 * level)
                let scale = 1.25 * (0.9 + 0.1 * level) * pulse
                dot.transform = CGAffineTransform(scaleX: scale, y: scale)
            }
        }

        /// 下一句开始前 0.8 秒两下心跳，开唱时回到原大小。
        private func heartbeatScale(secondsUntilNextLine: Double) -> CGFloat {
            let window: Double = 0.8
            guard secondsUntilNextLine > 0, secondsUntilNextLine <= window else { return 1 }
            let u = 1 - secondsUntilNextLine / window
            func pulse(_ center: Double, _ width: Double) -> Double {
                let d = (u - center) / width
                return exp(-d * d)
            }
            let beat = 0.16 * pulse(0.30, 0.085) + 0.11 * pulse(0.62, 0.085)
            let tail = min(max((1 - u) / 0.12, 0), 1)
            return CGFloat(1 + beat * tail)
        }

        private func startDotsLink() {
            guard dotLink == nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(tickInterludeDots))
            link.preferredFramesPerSecond = 30
            link.add(to: .main, forMode: .common)
            dotLink = link
        }

        private func stopDotsLink() {
            dotLink?.invalidate()
            dotLink = nil
        }

        @objc private func tickInterludeDots() {
            guard activeInterlude != nil else {
                stopDotsLink()
                return
            }
            applyInterludeDots()
        }

        func followInterlude(_ gap: Int, animated: Bool) {
            guard let sv = scrollView, let row = interludeRow, !row.isHidden else { return }
            let rowCenter = row.frame.midY
            let maxY = max(0, contentHeight() - sv.bounds.height)
            let y = min(max(0, rowCenter - sv.bounds.height * anchorRatio), maxY)
            sv.setContentOffset(CGPoint(x: 0, y: y), animated: animated)
        }

        // MARK: 跟随

        private func contentHeight() -> CGFloat {
            contentH
        }

        func follow(_ idx: Int, animated: Bool) {
            guard let sv = scrollView,
                  idx >= 0, idx < rowOffsets.count, idx < rowHeights.count else { return }
            let rowCenter = rowOffsets[idx] + rowHeights[idx] / 2
            let maxY = max(0, contentHeight() - sv.bounds.height)
            let y = min(max(0, rowCenter - sv.bounds.height * anchorRatio), maxY)
            sv.setContentOffset(CGPoint(x: 0, y: y), animated: animated)
        }

        // MARK: UIScrollViewDelegate

        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
            dragging = true
            paused = true
            idleWork?.cancel()
            setRuler(true)
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            // 标尺挂在定位线上：不管手指还在拖还是惯性滑动，都跟着内容走
            if rulerVisible {
                updateTimelineFrame()
                updateBrowsedLine()
            }
            guard dragging else { return }
            idleWork?.cancel()   // 滚动还在继续，刷新空闲计时
            startIdle()
        }

        func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
            if !decelerate {
                dragging = false
                startIdle()
            }
        }

        func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
            dragging = false
            startIdle()
        }

        /// 连续 5 秒没有滚动动作，退出浏览态并回到当前行
        private func startIdle() {
            idleWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                self.paused = false
                self.dragging = false
                self.setRuler(false)
                self.followCur = -1
                if let window = self.activeInterlude {
                    self.followInterlude(window.gap, animated: true)
                } else {
                    self.follow(self.cur, animated: true)
                }
            }
            idleWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
        }

        // MARK: 点行跳转

        @objc private func rowTapped(_ g: UITapGestureRecognizer) {
            guard let row = g.view, row.tag >= 0, row.tag < lines.count else { return }
            pick(row.tag)
        }

        private func pick(_ i: Int) {
            idleWork?.cancel()
            onPick(i)
            paused = false
            dragging = false
            setRuler(false)
            followCur = -1
            follow(i, animated: true)
        }

        /// 标尺上的圆形播放键：跳到定位线上那句并接着放
        func playFromBrowsed() {
            let i = browsedIndex
            guard i >= 0, i < lines.count else { return }
            idleWork?.cancel()
            paused = false
            dragging = false
            setRuler(false)
            onPlay(i)
            followCur = -1
            follow(i, animated: true)
        }

        // MARK: 时间标尺（Primuse 式：定位线上的细线 + 时间 + 播放键）

        private static func clockText(_ t: Double) -> String {
            let total = max(0, Int(t.rounded(.down)))
            return String(format: "%d:%02d", total / 60, total % 60)
        }

        /// 标尺始终横在定位线（当前行停靠的那条线）上，不随内容滚走
        private func updateTimelineFrame() {
            guard let sv = scrollView, let bar = timelineView else { return }
            let h = bar.bounds.height > 0 ? bar.bounds.height : 44
            let y = sv.contentOffset.y + sv.bounds.height * anchorRatio - h / 2
            bar.frame = CGRect(x: 0, y: y, width: sv.bounds.width, height: h)
        }

        /// 定位线上离得最近的那句就是标尺读数；换句了才刷新高亮
        private func updateBrowsedLine() {
            guard let sv = scrollView, !rowHeights.isEmpty else { return }
            let anchorY = sv.contentOffset.y + sv.bounds.height * anchorRatio
            var best = -1
            var bestD = CGFloat.greatestFiniteMagnitude
            for i in rowOffsets.indices where i < rowHeights.count {
                let center = rowOffsets[i] + rowHeights[i] / 2
                let d = abs(center - anchorY)
                if d < bestD { bestD = d; best = i }
            }
            guard best >= 0, best < lines.count else { return }
            guard best != browsedIndex else { return }
            browsedIndex = best
            timelineView?.setTime(Self.clockText(lines[best].time))
            timelineView?.bump()          // 换句给一次很轻的触感反馈
            refreshRows(animated: false)
        }

        private func setRuler(_ visible: Bool) {
            let show = visible && style.showTimeRuler && !lines.isEmpty
            guard show != rulerVisible else { return }
            rulerVisible = show
            if show {
                timelineView?.controlsOnLeft = style.alignIndex == 2
                updateTimelineFrame()
                browsedIndex = -1
                updateBrowsedLine()
                timelineView?.setVisible(true, animated: true)
                refreshRows(animated: false)
            } else {
                browsedIndex = -1
                timelineView?.setVisible(false, animated: true)
                refreshRows(animated: true)
            }
        }

        deinit {
            dotLink?.invalidate()
        }
    }
}

/// 拖动歌词时横在定位线上的标尺：一根朝歌词一侧淡出的细线，时间和圆形播放键收在对齐方向的另一侧
/// （歌词靠右时换到左边），尽量不压住正在看的那句。样式参照 Primuse 的 LyricsBrowseTimeline。
final class BrowseTimelineView: UIView {
    private let hairline = CAGradientLayer()
    private let timeLabel = UILabel()
    private let playButton = TimelinePlayButton(type: .system)
    private let haptic = UISelectionFeedbackGenerator()
    var onPlay: (() -> Void)?
    /// 歌词靠右对齐时，把时间和播放键放到左侧
    var controlsOnLeft = false { didSet { setNeedsLayout() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = true

        hairline.startPoint = CGPoint(x: 0, y: 0.5)
        hairline.endPoint = CGPoint(x: 1, y: 0.5)
        hairline.colors = [UIColor.white.withAlphaComponent(0).cgColor,
                           UIColor.white.withAlphaComponent(0.30).cgColor,
                           UIColor.white.withAlphaComponent(0.30).cgColor]
        hairline.locations = [0, 0.45, 1]
        layer.addSublayer(hairline)

        timeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        timeLabel.textColor = UIColor.white.withAlphaComponent(0.55)
        timeLabel.textAlignment = .center
        addSubview(timeLabel)

        playButton.tintColor = UIColor.white.withAlphaComponent(0.92)
        playButton.setImage(UIImage(systemName: "play.fill",
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .bold)),
                            for: .normal)
        playButton.backgroundColor = UIColor.white.withAlphaComponent(0.10)
        playButton.layer.cornerRadius = 12
        playButton.layer.borderWidth = 0.5
        playButton.layer.borderColor = UIColor.white.withAlphaComponent(0.16).cgColor
        playButton.hitPad = 10
        playButton.addTarget(self, action: #selector(tapped), for: .touchUpInside)
        addSubview(playButton)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// 标尺读数：定位线上那句的时间
    func setTime(_ text: String) {
        if timeLabel.text != text { timeLabel.text = text }
    }

    /// 换句时给一下很轻的触感，像标尺在刻度上走了一格
    func bump() {
        haptic.selectionChanged()
        haptic.prepare()
    }

    func setVisible(_ visible: Bool, animated: Bool) {
        let apply = {
            self.alpha = visible ? 1 : 0
            self.transform = visible ? .identity : CGAffineTransform(scaleX: 0.98, y: 0.98)
        }
        if animated {
            if visible { isHidden = false }
            UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction],
                           animations: apply) { _ in
                if !visible { self.isHidden = true }
            }
        } else {
            apply()
            isHidden = !visible
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let pad: CGFloat = 18
        let btn: CGFloat = 24
        let timeW: CGFloat = 34
        let gap: CGFloat = 2
        let midY = bounds.height / 2
        let left = pad
        let right = bounds.width - pad
        let hairH = max(1 / max(UIScreen.main.scale, 1), 0.5)

        var lineX = left
        var lineW = max(0, right - left)
        if controlsOnLeft {
            playButton.frame = CGRect(x: left, y: midY - btn / 2, width: btn, height: btn)
            timeLabel.frame = CGRect(x: left + btn + gap, y: 0, width: timeW, height: bounds.height)
            lineX = left + btn + gap + timeW + gap + 10
            lineW = max(0, right - lineX)
            hairline.startPoint = CGPoint(x: 1, y: 0.5)
            hairline.endPoint = CGPoint(x: 0, y: 0.5)
        } else {
            playButton.frame = CGRect(x: right - btn, y: midY - btn / 2, width: btn, height: btn)
            timeLabel.frame = CGRect(x: right - btn - gap - timeW, y: 0, width: timeW, height: bounds.height)
            let lineEnd = right - btn - gap - timeW - gap - 10
            lineW = max(0, lineEnd - left)
            hairline.startPoint = CGPoint(x: 0, y: 0.5)
            hairline.endPoint = CGPoint(x: 1, y: 0.5)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hairline.frame = CGRect(x: lineX, y: midY - hairH / 2, width: lineW, height: hairH)
        CATransaction.commit()
    }

    /// 只有圆形播放键接事件，标尺其余部分不挡歌词行的点按
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.05 else { return nil }
        let p = playButton.convert(point, from: self)
        return playButton.point(inside: p, with: event) ? playButton : nil
    }

    @objc private func tapped() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onPlay?()
    }
}

/// 圆形播放键本身只有 24pt，热区外扩到 44pt 好点
final class TimelinePlayButton: UIButton {
    var hitPad: CGFloat = 10
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -hitPad, dy: -hitPad).contains(point)
    }
}

// MARK: - 歌词设置面板（底部半屏，改完立即生效）

struct LyricSettingsPanel: View {
    @ObservedObject var style = LyricStyle.shared
    @ObservedObject var player = Player.shared
    @State private var fonts: [LyricFontOption] = FontLibrary.shared.options
    @State private var showImporter = false
    @State private var importError = ""
    @State private var showImportError = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    previewCard
                    stepperCard
                    colorCard
                    alignCard
                    fontCard
                    toggleCard
                }
                .padding(16)
                .padding(.bottom, 20)
            }
            .background(T.bg.ignoresSafeArea())
            .navigationTitle("歌词设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { player.showLyricSettings = false }
                        .font(.system(size: 15, weight: .semibold))
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: fontImportTypes) { result in
            switch result {
            case .success(let url):
                importFont(url)
            case .failure(let error):
                guard (error as NSError).code != NSUserCancelledError else { return }
                importError = error.localizedDescription
                showImportError = true
            }
        }
        .alert("字体导入失败", isPresented: $showImportError) {
            Button("好", role: .cancel) {}
        } message: {
            Text(importError)
        }
    }

    // MARK: 预览

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: CGFloat(style.lineSpacing) * 0.46) {
            Text("思念的海啸 把我困在孤岛")
                .font(style.swiftFont(size: CGFloat(style.fontSize), weight: .semibold))
                .foregroundColor(style.highlight)
            Text("漂流瓶写着 你别走好不好")
                .font(style.swiftFont(size: CGFloat(style.fontSize) * 0.94))
                .foregroundColor(T.dim)
        }
        .multilineTextAlignment(style.textAlignment)
        .frame(maxWidth: .infinity, alignment: style.frameAlign)
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(T.line, lineWidth: 0.5)
        )
    }

    // MARK: 数值调节

    private var stepperCard: some View {
        VStack(spacing: 4) {
            stepRow("字号", "\(Int(style.fontSize))",
                    minus: { setFontSize(style.fontSize - 1) },
                    plus: { setFontSize(style.fontSize + 1) })
            divider
            stepRow("行距", "\(Int(style.lineSpacing))",
                    minus: { setLineSpacing(style.lineSpacing - 2) },
                    plus: { setLineSpacing(style.lineSpacing + 2) })
            divider
            stepRow("偏移", String(format: "%+.1fs", style.offset),
                    minus: { setOffset(style.offset - 0.1) },
                    plus: { setOffset(style.offset + 0.1) })
            Text("偏移：歌词整体提前或延后，老歌对不上轴时用它")
                .font(.system(size: 11))
                .foregroundColor(T.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(T.line, lineWidth: 0.5)
        )
    }

    private func setFontSize(_ v: Double) {
        style.fontSize = min(max(v, 18), 36)
    }

    private func setLineSpacing(_ v: Double) {
        style.lineSpacing = min(max(v, 0), 30)
    }

    private func setOffset(_ v: Double) {
        style.offset = (min(max(v, -1), 1) * 10).rounded() / 10
    }

    private func stepRow(_ title: String, _ value: String,
                         minus: @escaping () -> Void,
                         plus: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(T.dim)
                .frame(width: 42, alignment: .leading)
            Spacer(minLength: 0)
            stepButton("minus", action: minus)
            Text(value)
                .font(.system(size: 14, weight: .medium).monospacedDigit())
                .foregroundColor(T.text)
                .frame(width: 62)
            stepButton("plus", action: plus)
        }
        .padding(.vertical, 6)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(T.text)
                .frame(width: 34, height: 34)
                .background(T.fill, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private var divider: some View {
        Rectangle()
            .fill(T.line)
            .frame(height: 0.5)
    }

    // MARK: 高亮色

    private var colorCard: some View {
        HStack(spacing: 12) {
            Text("高亮")
                .font(.system(size: 13))
                .foregroundColor(T.dim)
                .frame(width: 42, alignment: .leading)
            ForEach(LyricStyle.palette.indices, id: \.self) { i in
                Button { style.colorIndex = i } label: {
                    Circle()
                        .fill(Color(hex: LyricStyle.palette[i].hex))
                        .frame(width: 26, height: 26)
                        .overlay(
                            Circle().strokeBorder(T.text.opacity(style.colorIndex == i ? 0.85 : 0),
                                                  lineWidth: 2)
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(T.line, lineWidth: 0.5)
        )
    }

    // MARK: 对齐

    private var alignCard: some View {
        let titles = ["左对齐", "居中", "右对齐"]
        return HStack(spacing: 10) {
            ForEach(0..<titles.count, id: \.self) { i in
                Button { style.alignIndex = i } label: {
                    Text(titles[i])
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(style.alignIndex == i ? Color.white : T.dim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(style.alignIndex == i ? T.accent : T.fill,
                                    in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(T.line, lineWidth: 0.5)
        )
    }

    // MARK: 字体

    private var fontCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("字体")
                    .font(.system(size: 13))
                    .foregroundColor(T.dim)
                Spacer(minLength: 0)
                Button { showImporter = true } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                        Text("从文件导入")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(T.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(T.accent.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(fonts) { f in
                        let selected = style.fontID == f.id
                        Button { style.fontID = f.id } label: {
                            HStack(spacing: 5) {
                                Text(f.title)
                                    .font(Font(UIFont(name: f.id, size: 14) ?? .systemFont(ofSize: 14)))
                                    .lineLimit(1)
                                if f.custom {
                                    Text("本地")
                                        .font(.system(size: 9, weight: .medium))
                                        .opacity(0.75)
                                }
                            }
                            .foregroundColor(selected ? Color.white : T.dim)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(selected ? T.accent : T.fill, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 1)
            }

            if !fonts.contains(where: { $0.id == style.fontID }) {
                Text("当前字体不可用，已回退系统字体")
                    .font(.system(size: 11))
                    .foregroundColor(.orange.opacity(0.9))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(T.line, lineWidth: 0.5)
        )
    }

    // MARK: 开关

    private var toggleCard: some View {
        VStack(spacing: 0) {
            toggleRow("间奏提示点", "长间奏处显示三点标记，和歌词保持同一对齐",
                      isOn: $style.showInterludes)
            divider
            toggleRow("拖动显示时间标尺", "拖动歌词时在旁边显示每行时间",
                      isOn: $style.showTimeRuler)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(T.line, lineWidth: 0.5)
        )
    }

    private func toggleRow(_ title: String, _ subtitle: String,
                           isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(T.text)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(T.sub)
            }
        }
        .toggleStyle(SwitchToggleStyle(tint: T.accent))
        .padding(.vertical, 8)
    }

    // MARK: 字体导入

    private func importFont(_ url: URL) {
        do {
            let option = try FontLibrary.shared.importFont(from: url)
            fonts = FontLibrary.shared.options
            style.fontID = option.id
        } catch {
            importError = error.localizedDescription
            showImportError = true
        }
    }

    private var fontImportTypes: [UTType] {
        var types: [UTType] = [.font]
        for ext in ["ttf", "otf", "ttc"] {
            if let t = UTType(filenameExtension: ext) { types.append(t) }
        }
        return types
    }
}

/// 全屏歌词设置入口（RootView 里挂 .sheet，播放页不再自己叠浮层）
struct LyricSettingsSheet: View {
    var body: some View {
        LyricSettingsPanel()
    }
}

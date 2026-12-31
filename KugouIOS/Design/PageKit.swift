import SwiftUI
import UIKit

// MARK: - 页面大标题（与首页「乐库」同一套字阶，替代系统 inline 居中标题）

struct PageHeader<Trailing: View>: View {
    let title: String
    var inset: CGFloat = 16
    let trailing: Trailing

    init(title: String, inset: CGFloat = 16, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.inset = inset
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 26, weight: .heavy))
                .foregroundColor(T.text)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, inset)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, inset: CGFloat = 16) {
        self.init(title: title, inset: inset) { EmptyView() }
    }
}

// MARK: - 自绘分段控件（系统 .segmented 在浅色下选中态贴白卡、深色下选中态发灰）

struct KSegmented<Tag: Hashable>: View {
    let labels: [String]
    let tags: [Tag]
    @Binding var selection: Tag

    @Namespace private var ns

    var body: some View {
        HStack(spacing: 4) {
            ForEach(labels.indices, id: \.self) { i in
                let on = tags[i] == selection
                Button {
                    guard !on else { return }
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        selection = tags[i]
                    }
                } label: {
                    Text(labels[i])
                        .font(.system(size: 12.5, weight: on ? .semibold : .regular))
                        .foregroundColor(on ? T.text : T.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: T.r.thumb, style: .continuous)
                                    .fill(T.segOn)
                                    .shadow(color: Color.black.opacity(0.08), radius: 3, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "kseg", in: ns)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(T.fill, in: RoundedRectangle(cornerRadius: T.r.chip, style: .continuous))
    }
}

// MARK: - 流式布局（宽度按内容自适应，一行放不下就换行）

struct WrapLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? (UIScreen.main.bounds.width - 32)
        return measure(maxWidth: width, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect,
                       proposal: ProposedViewSize,
                       subviews: Subviews,
                       cache: inout Void) {
        let result = measure(maxWidth: bounds.width, subviews: subviews)
        for (i, sub) in subviews.enumerated() {
            let size = sub.sizeThatFits(.unspecified)
            sub.place(at: CGPoint(x: bounds.minX + result.points[i].x,
                                  y: bounds.minY + result.points[i].y),
                      anchor: .topLeading,
                      proposal: ProposedViewSize(size))
        }
    }

    private func measure(maxWidth: CGFloat, subviews: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var points: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0
        var usedW: CGFloat = 0

        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowH + lineSpacing
                rowH = 0
            }
            points.append(CGPoint(x: x, y: y))
            usedW = max(usedW, min(maxWidth, x + size.width))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        return (CGSize(width: usedW, height: y + rowH), points)
    }
}

// MARK: - 滚动偏移读取

/// 直接读所在 UIScrollView 的 contentOffset：SwiftUI 的 Preference + GeometryReader
/// 在部分层级下拿不到滚动量，头部吸附这类效果用这个更稳。
struct ScrollOffsetReader: UIViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeUIView(context: Context) -> UIView {
        let v = UIView(frame: .zero)
        v.backgroundColor = .clear
        v.isUserInteractionEnabled = false
        DispatchQueue.main.async { context.coordinator.attach(from: v, attempt: 0) }
        return v
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    final class Coordinator {
        private let onChange: (CGFloat) -> Void
        private var token: NSKeyValueObservation?
        private weak var scrollView: UIScrollView?

        init(onChange: @escaping (CGFloat) -> Void) { self.onChange = onChange }

        func attach(from view: UIView, attempt: Int) {
            var p: UIView? = view.superview
            while let cur = p {
                if let sv = cur as? UIScrollView {
                    bind(sv)
                    return
                }
                p = cur.superview
            }
            guard attempt < 10 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak view] in
                guard let view = view else { return }
                self.attach(from: view, attempt: attempt + 1)
            }
        }

        private func bind(_ sv: UIScrollView) {
            guard scrollView !== sv else { return }
            scrollView = sv
            token = sv.observe(\.contentOffset, options: [.new, .initial]) { [weak self] sv, _ in
                let y = sv.contentOffset.y + sv.adjustedContentInset.top
                DispatchQueue.main.async { self?.onChange(y) }
            }
        }

        deinit { token?.invalidate() }
    }
}

// MARK: - 底部面板（自己画，避开系统 sheet 的大圆角与左右留白）

extension View {
    /// fullScreenCover 里透出底下的页面（iOS 16.4+；更低版本退化为不透明）
    @ViewBuilder
    func kClearCoverBackground() -> some View {
        if #available(iOS 16.4, *) {
            self.presentationBackground(.clear)
        } else {
            self
        }
    }
}

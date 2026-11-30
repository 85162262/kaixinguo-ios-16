import SwiftUI
#if os(iOS)
import UIKit
#endif

/// KXEmptyState 顶替 iOS 17 才有的 ContentUnavailableView：标题、说明和
/// 一两个按钮，样式尽量贴近系统那套。
struct KXEmptyState<Label: View, Description: View, Actions: View>: View {
    let label: Label
    let message: Description
    let actions: Actions

    init(@ViewBuilder label: () -> Label,
         @ViewBuilder description: () -> Description = { EmptyView() },
         @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.label = label()
        self.message = description()
        self.actions = actions()
    }

    init(_ title: String, systemImage: String, description: Text? = nil)
    where Label == SwiftUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
        self.label = SwiftUI.Label(title, systemImage: systemImage)
        self.message = description
        self.actions = EmptyView()
    }

    var body: some View {
        VStack(spacing: 12) {
            label
                .labelStyle(.titleAndIcon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            message
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            actions
                .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// 触感反馈：iOS 17 的 .sensoryFeedback 在 iOS 16 上不存在，用系统的手感
/// 生成器代替。tvOS 没有触感，调用是空操作。
enum KXFeedback {
    enum Kind {
        case selection
        case light
        case medium
        case success
    }

    static func play(_ kind: Kind) {
        #if os(iOS)
        switch kind {
        case .selection:
            UISelectionFeedbackGenerator().selectionChanged()
        case .light:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .medium:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .success:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        #endif
    }
}

/// iOS 18 的 onGeometryChange 在 iOS 16 上不存在：用 GeometryReader +
/// preference 报尺寸，等值变了再回调。
private struct KXSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

extension View {
    /// 尺寸变化时回调，不在布局里插一层可见的东西。
    func kxOnSizeChange(_ action: @escaping (CGSize) -> Void) -> some View {
        background(
            GeometryReader { g in
                Color.clear.preference(key: KXSizeKey.self, value: g.size)
            }
        )
        .onPreferenceChange(KXSizeKey.self) { action($0) }
    }
}

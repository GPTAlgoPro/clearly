#if os(iOS)
import SwiftUI
import ClearlyCore

/// Always-visible document chrome for iOS: Edit/Preview switcher plus Find
/// and Outline. Lives outside `DocumentGroup`'s navigation toolbar so these
/// actions cannot be swallowed by the system document title-menu chevron.
struct ModeBar_iOS: View {
    @Binding var viewMode: ViewMode
    let isFindVisible: Bool
    let onFind: () -> Void
    let onOutline: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selectionNamespace

    static let barHeight: CGFloat = 44

    var body: some View {
        HStack(spacing: 12) {
            chromeButton(
                systemImage: "magnifyingglass",
                label: "Find in note",
                isActive: isFindVisible,
                action: onFind
            )

            Spacer(minLength: 0)
            modePill
            Spacer(minLength: 0)

            chromeButton(
                systemImage: "list.bullet.indent",
                label: "Outline",
                isActive: false,
                action: onOutline
            )
        }
        .frame(height: Self.barHeight)
        .padding(.horizontal, 16)
        .background(Theme.backgroundColorSwiftUI)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.separatorColor(inDark: colorScheme == .dark))
                .frame(height: 1)
        }
        .accessibilityElement(children: .contain)
    }

    private var modePill: some View {
        HStack(spacing: 2) {
            segment(.edit, title: "Edit", systemImage: "square.and.pencil")
            segment(.preview, title: "Preview", systemImage: "eye")
        }
        .padding(3)
        .background(
            Capsule(style: .continuous)
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.06))
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("View mode")
    }

    @ViewBuilder
    private func segment(_ mode: ViewMode, title: String, systemImage: String) -> some View {
        let isSelected = viewMode == mode

        Button {
            guard viewMode != mode else { return }
            if reduceMotion {
                viewMode = mode
            } else {
                withAnimation(Theme.Motion.snappy) {
                    viewMode = mode
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .frame(minHeight: 32)
            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(Theme.backgroundColorSwiftUI)
                        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 2, x: 0, y: 1)
                        .matchedGeometryEffect(id: "modeSelection", in: selectionNamespace)
                }
            }
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) mode")
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private func chromeButton(
        systemImage: String,
        label: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isActive ? Theme.accentColorSwiftUI : Color.secondary)
                .frame(width: 36, height: 36)
                .background {
                    if isActive {
                        Circle()
                            .fill(Theme.accentColorSwiftUI.opacity(0.14))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isActive ? [.isSelected, .isButton] : .isButton)
    }
}
#endif

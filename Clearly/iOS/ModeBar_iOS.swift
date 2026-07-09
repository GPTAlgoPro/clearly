#if os(iOS)
import SwiftUI
import ClearlyCore

/// Always-visible Edit / Preview switcher for iOS.
/// Lives outside `DocumentGroup`'s navigation toolbar so the preview entry
/// cannot be swallowed by the system document chrome (title menu chevron).
struct ModeBar_iOS: View {
    @Binding var viewMode: ViewMode
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selectionNamespace

    static let barHeight: CGFloat = 44

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            modePill
            Spacer(minLength: 0)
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
        .accessibilityLabel("View mode")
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
}
#endif

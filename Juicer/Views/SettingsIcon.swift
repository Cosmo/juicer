import SwiftUI

/// A white symbol on a coloured rounded square, like the icons in System Settings.
struct SettingsIcon: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 20

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
            .fill(color.gradient)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.55, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// Juicer's own icon, as large as a SettingsIcon of the same size.
struct AppIcon: View {
    var size: CGFloat = 20

    var body: some View {
        // macOS leaves a margin for the shadow: the tile is 824 of the image's 1024 points.
        Image(nsImage: NSApplication.shared.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .frame(width: size * 1024 / 824, height: size * 1024 / 824)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

extension Category {
    var color: Color {
        switch self {
        case .visualEffects: .blue
        case .animations: .purple
        case .indexing: .gray
        case .assistants: .pink
        case .background: .green
        case .continuity: .indigo
        case .safari: .cyan
        case .power: .orange
        }
    }
}

/// The header at the top of a pane: a large icon, the title and one sentence.
struct PaneHeader<Icon: View>: View {
    let title: String
    let summary: String
    @ViewBuilder let icon: Icon

    var body: some View {
        VStack(spacing: 8) {
            icon
            Text(title)
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

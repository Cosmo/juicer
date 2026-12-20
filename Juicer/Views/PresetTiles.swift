import SwiftUI

/// The three presets as picture tiles, like the Appearance choice in System Settings.
struct PresetTiles: View {
    @Environment(JuicerModel.self) private var model

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            ForEach([Preset.appleDefaults, .lite, .max]) { preset in
                PresetTile(preset: preset, isSelected: model.matchingPreset == preset) {
                    model.choose(preset)
                }
                .disabled(model.isLoading || model.isApplying)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct PresetTile: View {
    let preset: Preset
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                DesktopPreview(preset: preset)
                    .frame(width: 132, height: 86)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12))
                    }
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 3)
                    }
                Text(preset.title)
                    .font(.callout.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help(preset.summary)
    }
}

/// A miniature desktop showing what a preset does to the screen.
struct DesktopPreview: View {
    let preset: Preset

    private var isPlain: Bool { preset != .appleDefaults }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .topLeading) {
                wallpaper

                menuBar(size: size)

                if !isPlain {
                    // Desktop widgets.
                    VStack(spacing: 3) {
                        widget(width: size.width * 0.2, height: size.height * 0.17)
                        widget(width: size.width * 0.2, height: size.height * 0.12)
                    }
                    .offset(x: size.width * 0.05, y: size.height * 0.16)
                }

                window(size: size)
                    .offset(x: size.width * (isPlain ? 0.16 : 0.3), y: size.height * 0.18)

                dock(size: size)
                    .frame(width: size.width, height: size.height, alignment: .bottom)
                    .offset(y: -size.height * 0.05)
            }
        }
    }

    @ViewBuilder
    private var wallpaper: some View {
        if isPlain {
            Color(red: 0.42, green: 0.44, blue: 0.48)
        } else {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.16, green: 0.36, blue: 0.86), Color(red: 0.62, green: 0.32, blue: 0.82), Color(red: 1.0, green: 0.56, blue: 0.36)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(Color(red: 1.0, green: 0.8, blue: 0.45).opacity(0.8))
                    .frame(width: 34, height: 34)
                    .blur(radius: 6)
                    .offset(x: 36, y: 18)
            }
        }
    }

    /// Fewer status items in the menu bar stand for fewer things running in the background.
    private func menuBar(size: CGSize) -> some View {
        let items = switch preset {
        case .appleDefaults: 4
        case .lite: 2
        case .max: 1
        }
        return HStack(spacing: 2.5) {
            Capsule().fill(Color.primary.opacity(0.5)).frame(width: 8, height: 2)
            Capsule().fill(Color.primary.opacity(0.3)).frame(width: 12, height: 2)
            Spacer()
            ForEach(0..<items, id: \.self) { _ in
                Circle().fill(Color.primary.opacity(0.45)).frame(width: 3, height: 3)
            }
        }
        .padding(.horizontal, 5)
        .frame(width: size.width, height: 7)
        .background(isPlain ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor)) : AnyShapeStyle(.ultraThinMaterial))
    }

    private func widget(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(.ultraThinMaterial)
            .frame(width: width, height: height)
    }

    private func window(size: CGSize) -> some View {
        let width = size.width * 0.62
        let height = size.height * 0.5
        return VStack(spacing: 0) {
            HStack(spacing: 2) {
                ForEach([Color.red, .yellow, .green], id: \.self) { color in
                    Circle().fill(color.opacity(0.9)).frame(width: 3.5, height: 3.5)
                }
                Spacer()
            }
            .padding(.horizontal, 4)
            .frame(height: 9)
            HStack(spacing: 0) {
                // Sidebar: glass by default, solid once transparency is reduced.
                Rectangle()
                    .fill(isPlain ? AnyShapeStyle(Color(nsColor: .underPageBackgroundColor)) : AnyShapeStyle(.thinMaterial))
                    .frame(width: width * 0.3)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(0..<4) { index in
                        Capsule()
                            .fill(Color.primary.opacity(0.14))
                            .frame(width: width * (index.isMultiple(of: 2) ? 0.42 : 0.3), height: 2.5)
                    }
                }
                .padding(5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color(nsColor: .windowBackgroundColor))
            }
        }
        .frame(width: width, height: height)
        .background(isPlain ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor)) : AnyShapeStyle(.regularMaterial))
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .shadow(color: .black.opacity(isPlain ? 0.15 : 0.35), radius: isPlain ? 1 : 5, y: isPlain ? 0.5 : 2)
    }

    private func dock(size: CGSize) -> some View {
        let colors: [Color] = [.blue, .green, .orange, .pink, .purple, .teal]
        return HStack(spacing: 2.5) {
            ForEach(Array(colors.enumerated()), id: \.offset) { index, color in
                // The default Dock magnifies the icon under the pointer.
                let magnified = !isPlain && index == 2
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(color.gradient)
                    .frame(width: magnified ? 10 : 7, height: magnified ? 10 : 7)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .background {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(isPlain ? AnyShapeStyle(Color(white: 0.82)) : AnyShapeStyle(.ultraThinMaterial))
        }
    }
}

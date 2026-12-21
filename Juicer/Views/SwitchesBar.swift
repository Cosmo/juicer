import SwiftUI

/// How many switches are on in each category, as one bar like Storage in System Settings.
struct SwitchesBar: View {
    @Environment(JuicerModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selection: SidebarItem?

    private var segments: [(category: Category, on: Int, total: Int)] {
        Category.allCases.map { category in
            let items = Catalog.items(in: category)
            return (category, model.onCount(items), model.toggleCount(items))
        }
    }

    var body: some View {
        let rawTotal = segments.reduce(0) { $0 + $1.total }
        let total = max(rawTotal, 1)
        let on = segments.reduce(0) { $0 + $1.on }
        let active = segments.filter { $0.on > 0 }

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Switches on")
                Spacer()
                Text("\(on) of \(rawTotal)")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)

            GeometryReader { geometry in
                let gaps = CGFloat(max(active.count - 1, 0)) * 1.5
                let usable = max(geometry.size.width - gaps, 0)
                HStack(spacing: 1.5) {
                    ForEach(active, id: \.category) { segment in
                        Rectangle()
                            .fill(segment.category.color.gradient)
                            .frame(width: max(usable * CGFloat(segment.on) / CGFloat(total), 2))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .frame(height: 14)
            .animation(reduceMotion ? nil : .default, value: segments.map(\.on))
            .accessibilityHidden(true)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(segments, id: \.category) { segment in
                    Button {
                        selection = .category(segment.category)
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(segment.category.color)
                                .frame(width: 8, height: 8)
                            Text(segment.category.title)
                            Text("\(segment.on)/\(segment.total)")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .font(.callout)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(segment.category.title), \(segment.on) of \(segment.total) on")
                    .help("Show \(segment.category.title)")
                }
            }
        }
        .padding(.vertical, 4)
    }
}

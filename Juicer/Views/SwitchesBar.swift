import SwiftUI

/// How many switches are on in each category, as one bar like Storage in System Settings.
struct SwitchesBar: View {
    @Environment(JuicerModel.self) private var model
    @Binding var selection: SidebarItem?

    private var segments: [(category: Category, on: Int, total: Int)] {
        Category.allCases.map { category in
            let items = Catalog.items(in: category)
            return (category, model.onCount(items), model.toggleCount(items))
        }
    }

    var body: some View {
        let total = max(segments.map(\.total).reduce(0, +), 1)
        let on = segments.map(\.on).reduce(0, +)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Switches on")
                Spacer()
                Text("\(on) of \(segments.map(\.total).reduce(0, +))")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            GeometryReader { geometry in
                HStack(spacing: 1.5) {
                    ForEach(segments.filter { $0.on > 0 }, id: \.category) { segment in
                        Rectangle()
                            .fill(segment.category.color.gradient)
                            .frame(width: max(geometry.size.width * CGFloat(segment.on) / CGFloat(total) - 1.5, 2))
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.primary.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .frame(height: 14)
            .animation(.default, value: on)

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
                    .help("Show \(segment.category.title)")
                }
            }
        }
        .padding(.vertical, 4)
    }
}

import SwiftUI

struct CategoryView: View {
    let category: Category

    var body: some View {
        Form {
            Section {
                PaneHeader(title: category.title, summary: category.summary) {
                    SettingsIcon(symbol: category.symbol, color: category.color, size: 52)
                }
            }
            Section {
                ForEach(Catalog.items(in: category)) { item in
                    SwitchRow(item: item)
                }
            } footer: {
                if let footnote = category.footnote {
                    Text(footnote)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(category.title)
    }
}

struct SwitchRow: View {
    @Environment(JuicerModel.self) private var model
    let item: Switch

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            InfoButton(item: item)
            // A fixed width keeps the ⓘ buttons in one column whether a row has a toggle or a button.
            control
                .frame(width: 80, alignment: .trailing)
        }
    }

    private var subtitle: String {
        switch model.state(item) {
        case .unavailable(let reason), .unknown(let reason): reason
        default: item.summary
        }
    }

    @ViewBuilder
    private var control: some View {
        switch model.state(item) {
        case nil:
            ProgressView().controlSize(.small)
        case .manual:
            if let pane = item.settingsPane {
                Button("Open…") { model.openSettings(pane) }
                    .accessibilityLabel("Open \(pane.location) in System Settings")
            }
        case .on, .off:
            Toggle(item.title, isOn: Binding(
                get: { model.desired[item.id] ?? false },
                set: { model.desired[item.id] = $0 }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .disabled(model.isLoading || model.isApplying)
        default:
            Toggle(item.title, isOn: .constant(false))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .disabled(true)
                .accessibilityHint(subtitle)
        }
    }
}

/// The ⓘ button with everything that doesn't fit in a row.
struct InfoButton: View {
    let item: Switch
    @State private var isShown = false

    var body: some View {
        Button {
            isShown.toggle()
        } label: {
            Image(systemName: "info.circle")
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("More about \(item.title)")
        .help("More about \(item.title)")
        .popover(isPresented: $isShown, arrowEdge: .trailing) {
            InfoPopover(item: item)
        }
    }
}

private struct InfoPopover: View {
    let item: Switch

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item.title).font(.headline)
            if item.savesDetail != item.summary {
                Text(item.savesDetail)
            }
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text("Frees up").foregroundStyle(.secondary)
                    Text(ListFormatter.localizedString(byJoining: item.saves.map(\.rawValue)))
                }
                .accessibilityElement(children: .combine)
                GridRow {
                    Text("You lose").foregroundStyle(.secondary)
                    Text(item.loses)
                }
                .accessibilityElement(children: .combine)
                if let followUp = item.followUp.label {
                    GridRow {
                        Text("When").foregroundStyle(.secondary)
                        Text(followUp)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let pane = item.settingsPane {
                    GridRow {
                        Text("Where").foregroundStyle(.secondary)
                        Text("System Settings › \(pane.location). \(pane.instruction)")
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if item.needsAdmin || item.note != nil || item.unverified || item.risk == .high {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    if item.risk == .high {
                        Label("Turn this on only if you're sure. It's never part of a preset.", systemImage: "exclamationmark.triangle")
                    }
                    if item.needsAdmin {
                        Label("Asks for an administrator password.", systemImage: "lock")
                    }
                    if let note = item.note {
                        Label(note, systemImage: "info.circle")
                    }
                    if item.unverified {
                        Label("Not yet confirmed on this version of macOS.", systemImage: "questionmark.circle")
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 320, alignment: .leading)
        .padding(16)
    }
}

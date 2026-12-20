import SwiftUI

struct OverviewView: View {
    @Environment(JuicerModel.self) private var model

    var body: some View {
        Form {
            Section {
                PaneHeader(
                    symbol: "bolt.fill", color: .orange, title: "Juicer",
                    summary: "Turn off effects and background work that a Raspberry Pi can't spare.")
            }

            Section {
                Picker("Preset", selection: presetBinding) {
                    ForEach(Preset.allCases) { preset in
                        Text(preset.title).tag(Optional(preset))
                    }
                    if model.matchingPreset == nil {
                        Divider()
                        Text("Custom").tag(Preset?.none)
                    }
                }
                .disabled(model.isLoading || model.isApplying)
            } footer: {
                Text(model.matchingPreset?.summary ?? "You've chosen your own combination of switches.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if !model.checklist.isEmpty {
                Section {
                    ForEach(model.checklist) { item in
                        LabeledContent {
                            if let pane = item.settingsPane {
                                Button("Open…") { model.openSettings(pane) }
                            }
                        } label: {
                            Text(item.title)
                            if let pane = item.settingsPane {
                                Text("System Settings › \(pane.location)")
                            }
                        }
                    }
                } header: {
                    Text(model.lastPreset == .appleDefaults ? "Turn these back on in System Settings" : "Change these in System Settings")
                }
            }

            Section {
                LabeledContent("Switches on") {
                    if model.isLoading {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("\(model.onCount(Catalog.all)) of \(model.toggleCount(Catalog.all))")
                    }
                }
            } footer: {
                Text("Nothing changes until you click Apply. Juicer remembers each setting before changing it, so Apple Defaults can put it back.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Juicer")
    }

    private var presetBinding: Binding<Preset?> {
        Binding(
            get: { model.matchingPreset },
            set: { if let preset = $0 { model.choose(preset) } })
    }
}

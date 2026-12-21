import SwiftUI

struct OverviewView: View {
    @Environment(JuicerModel.self) private var model
    @Binding var selection: SidebarItem?

    var body: some View {
        Form {
            Section {
                PaneHeader(
                    symbol: "bolt.fill", color: .orange, title: "Juicer",
                    summary: "Turn off effects and background work that a Raspberry Pi can't spare.")
            }

            Section {
                VStack(spacing: 14) {
                    PresetTiles()
                    Text(presetDescription)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            } header: {
                Text("Preset")
            }

            if !model.checklist.isEmpty {
                Section {
                    ForEach(model.checklist) { item in
                        LabeledContent {
                            if let pane = item.settingsPane {
                                Button("Open…") { model.openSettings(pane) }
                                    .accessibilityLabel("Open \(pane.location) in System Settings")
                            }
                        } label: {
                            if model.lastPreset == .appleDefaults, let pane = item.settingsPane {
                                Text(pane.location)
                                Text("System Settings › \(pane.location)")
                            } else {
                                Text(item.title)
                                if let pane = item.settingsPane {
                                    Text("System Settings › \(pane.location) — \(pane.instruction)")
                                }
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text(model.lastPreset == .appleDefaults ? "Check these in System Settings" : "Change these in System Settings")
                        Spacer()
                        Button("Hide") { model.dismissChecklist() }
                            .buttonStyle(.borderless)
                    }
                } footer: {
                    if model.lastPreset == .appleDefaults {
                        Text("Juicer can't read these settings. If you changed them earlier, turn them back on in System Settings.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                if model.isLoading || model.states.isEmpty {
                    HStack {
                        Text("Reading your settings…").foregroundStyle(.secondary)
                        Spacer()
                        ProgressView().controlSize(.small)
                    }
                } else {
                    SwitchesBar(selection: $selection)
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

    private var presetDescription: String {
        if model.isLoading || model.states.isEmpty { return "Reading your current settings…" }
        if let preset = model.matchingPreset { return preset.summary }
        return "Custom: you've chosen your own combination of switches."
    }
}

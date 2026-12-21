import SwiftUI

enum SidebarItem: Hashable {
    case overview
    case category(Category)
}

struct ContentView: View {
    @Environment(JuicerModel.self) private var model
    @State private var selection: SidebarItem? = .overview

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Label {
                    Text("Juicer")
                } icon: {
                    SettingsIcon(symbol: "bolt.fill", color: .orange)
                }
                .tag(SidebarItem.overview)

                Section {
                    ForEach(Category.allCases) { category in
                        Label {
                            Text(category.title)
                        } icon: {
                            SettingsIcon(symbol: category.symbol, color: category.color)
                        }
                        .tag(SidebarItem.category(category))
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 230)
        } detail: {
            Group {
                switch selection {
                case .category(let category):
                    CategoryView(category: category)
                default:
                    OverviewView(selection: $selection)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !model.pendingChanges.isEmpty || model.isApplying {
                    ApplyBar()
                }
            }
        }
        .sheet(isPresented: Binding(get: { model.report != nil }, set: { if !$0 { model.finishReport() } })) {
            if let report = model.report {
                ReportView(report: report)
            }
        }
        .task {
            guard !ProcessInfo.processInfo.isRunningTests else { return }
            await model.refresh()
        }
    }
}

/// Shown at the bottom of the window while there are changes that haven't been applied.
struct ApplyBar: View {
    @Environment(JuicerModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            let count = model.pendingChanges.count
            Text(model.isApplying
                ? "Applying changes…"
                : (count == 1 ? "1 change not applied" : "\(count) changes not applied"))
                .foregroundStyle(.secondary)
            Spacer()
            if model.isApplying {
                ProgressView().controlSize(.small)
            }
            Button("Revert") { model.discard() }
                .disabled(model.isLoading || model.isApplying)
            Button("Apply") { Task { await model.apply() } }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(model.isLoading || model.isApplying)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

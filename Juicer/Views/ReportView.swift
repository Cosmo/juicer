import SwiftUI

struct ReportView: View {
    @Environment(JuicerModel.self) private var model
    let report: ApplyReport

    /// Only the switches that need the user's attention.
    private var problems: [(item: Switch, message: String)] {
        Catalog.all.compactMap { item in
            switch report.outcomes[item.id] {
            case .failed(let message), .skipped(let message): (item, message)
            default: nil
            }
        }
    }

    private var needsFullDiskAccess: Bool {
        problems.contains {
            $0.message.contains("Could not write domain")
                || $0.item.id == "reduce-transparency"
                || $0.item.id == "reduce-motion"
        }
    }

    private var anyApplied: Bool {
        report.outcomes.values.contains(.done)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                SettingsIcon(symbol: problems.isEmpty ? "checkmark" : "exclamationmark",
                             color: problems.isEmpty ? .green : .orange, size: 36)
                Text(problems.isEmpty ? "Changes applied" : (anyApplied ? "Some changes weren't applied" : "No changes were applied"))
                    .font(.headline)
            }

            if report.adminCancelled {
                Text("The password prompt was cancelled, so settings that need an administrator weren't changed.")
                    .foregroundStyle(.secondary)
            }

            if !problems.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(problems, id: \.item.id) { problem in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(problem.item.title)
                                Text(problem.message)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 220)
            }

            if needsFullDiskAccess {
                HStack {
                    Text("Allow Juicer in Full Disk Access, then apply again.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Open…") { model.openFullDiskAccess() }
                }
            }

            ForEach(followUps, id: \.self) { text in
                Text(text).foregroundStyle(.secondary)
            }

            if !model.checklist.isEmpty {
                Text("Some settings can only be changed in System Settings. They're listed on the Juicer page.")
                    .foregroundStyle(.secondary)
            }

            HStack {
                Spacer()
                Button("Done") { model.finishReport() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420)
        .onExitCommand { model.finishReport() }
    }

    private var followUps: [String] {
        var texts: [String] = []
        if report.followUps.contains(.logOut) { texts.append("Log out and back in to finish.") }
        if report.followUps.contains(.relaunchApps) { texts.append("Apps that are open now pick up some changes when you reopen them.") }
        return texts
    }
}

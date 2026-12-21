import SwiftUI

@main
struct JuicerApp: App {
    @State private var model = JuicerModel.live()

    var body: some Scene {
        Window("Juicer", id: "main") {
            ContentView()
                .environment(model)
                .frame(minWidth: 860, minHeight: 580)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(after: .toolbar) {
                Button("Refresh") { Task { await model.refresh() } }
                    .keyboardShortcut("r")
                    .disabled(model.isLoading || model.isApplying)
            }
        }
    }
}

extension ProcessInfo {
    var isRunningTests: Bool {
        environment["XCTestConfigurationFilePath"] != nil
            || environment["XCTestBundlePath"] != nil
            || environment["XCTestSessionIdentifier"] != nil
            || NSClassFromString("XCTestCase") != nil
    }
}

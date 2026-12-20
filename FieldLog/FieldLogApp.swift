import SwiftData
import SwiftUI

@main
struct FieldLogApp: App {
    @State private var store: VisitStore?
    @State private var failed = false
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if let store {
                    TodayView(store: store)
                        .modelContext(store.context)
                } else if failed {
                    ContentUnavailableView {
                        Label("Couldn’t open visits", systemImage: "externaldrive.badge.exclamationmark")
                    } description: {
                        Text("Check your available storage and try again. Your data hasn’t been reset.")
                    } actions: {
                        Button("Try again", action: openStore)
                    }
                } else {
                    ProgressView().task { openStore() }
                }
            }
            .tint(.pine)
            .preferredColorScheme(.light)
            .onChange(of: phase) { _, phase in
                if phase == .active { store?.sync() }
            }
        }
    }

    private func openStore() {
        do {
            var root = URL.applicationSupportDirectory
            #if DEBUG
            if let name = ProcessInfo.processInfo.environment["FIELDLOG_TEST_ID"], let id = UUID(uuidString: name) {
                root = root.appending(path: id.uuidString)
            }
            #endif
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            let config = ModelConfiguration(url: root.appending(path: "visits.store"), cloudKitDatabase: .none)
            let container = try ModelContainer(for: Visit.self, configurations: config)
            let service = LocalEndpoint(directory: root.appending(path: "Stub"))
            let store = VisitStore(context: container.mainContext, endpoint: service)
            #if DEBUG
            store.simulateOffline = ProcessInfo.processInfo.arguments.contains("-offline")
            #endif
            self.store = store
            store.start()
        } catch {
            failed = true
        }
    }
}

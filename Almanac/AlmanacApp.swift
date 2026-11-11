import AlmanacKit
import SwiftUI
#if os(iOS)
import BackgroundTasks
#endif

@main
struct AlmanacApp: App {
    @State private var model = AppModel(arguments: ProcessInfo.processInfo.arguments)
    @Environment(\.scenePhase) private var scenePhase

    private static let syncTaskID = "com.nicholai.almanac.sync"
    private static let macSyncInterval: Duration = .seconds(15 * 60)

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .preferredColorScheme(.dark)
                .tint(Theme.gold)
                .task { await model.sync() }
                #if os(macOS)
                .task {
                    while !Task.isCancelled {
                        try? await Task.sleep(for: Self.macSyncInterval)
                        await model.sync()
                    }
                }
                .frame(minWidth: 1000, minHeight: 600)
                #endif
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: Task { await model.sync() }
            #if os(iOS)
            case .background: Self.scheduleBackgroundSync()
            #endif
            default: break
            }
        }
        #if os(iOS)
        .backgroundTask(.appRefresh(Self.syncTaskID)) {
            await Self.scheduleBackgroundSync()
            await model.sync()
        }
        #endif
        #if os(macOS)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Event") { NotificationCenter.default.post(name: .newEvent, object: nil) }
                    .keyboardShortcut("n")
            }
            CommandMenu("Calendar") {
                Button("Refresh") { Task { await model.sync() } }.keyboardShortcut("r")
            }
        }
        #endif
    }

    #if os(iOS)
    private static func scheduleBackgroundSync() {
        let request = BGAppRefreshTaskRequest(identifier: syncTaskID)
        request.earliestBeginDate = .now + 3_600
        try? BGTaskScheduler.shared.submit(request)
    }
    #endif
}

extension Notification.Name {
    static let newEvent = Notification.Name("AlmanacNewEvent")
}

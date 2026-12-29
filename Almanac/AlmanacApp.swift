import AlmanacKit
import SharedUI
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

    init() {
        SharedTheme.appDefault = .almanac
        #if os(macOS)
        // Loads a build staged by scripts/install-mac by itself, so nothing replaces the bundle while it runs.
        LiveReload.start()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .sharedTheme(.almanac)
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
                #if os(iOS)
                .followsLookIcons(appGroup: CacheStore.appGroup)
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
        .commands { CalendarCommands(model: model) }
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

import Foundation
import UIKit

/// Tareas locales de mantenimiento en segundo plano documentadas en `architecture.md`.
@MainActor
public final class MaintenanceJobsService {
    private var memoryObserver: NSObjectProtocol?

    public init() {}

    public func runStartupJobs(
        sqliteRepo: SQLiteLocalRepository?,
        coordinator: DesktopCoordinator
    ) {
        Task {
            try? await sqliteRepo?.markInterruptedDownloadsFailed()
            _ = await AdBlockRuleService.shared.compileIfNeeded()
        }

        if memoryObserver == nil {
            memoryObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didReceiveMemoryWarningNotification,
                object: nil,
                queue: .main
            ) { [weak coordinator] _ in
                Task { @MainActor in
                    guard let coordinator else { return }
                    let minimizedTabIDs = coordinator.windows
                        .filter { $0.isMinimized }
                        .flatMap { window in coordinator.tabs(for: window.id).map(\.id) }
                    for tabID in minimizedTabIDs where coordinator.mobileFallbackTabID != tabID {
                        WebViewPool.shared.releaseWebView(for: tabID)
                    }
                }
            }
        }
    }
}

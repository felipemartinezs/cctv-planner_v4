import Foundation
import SwiftUI

/// Manages the lifecycle of opening a store: download snapshot, PDF, progress.
/// Acts as the central data source for the active store.
@MainActor
@Observable
class StoreManager {
    // MARK: - State

    var stores: [Store] = []
    var isLoadingStores = false

    var activeStore: Store?
    var snapshot: ProjectSnapshot?
    var pdfData: Data?
    var progressByKey: [String: DeviceProgress] = [:]
    var isLoadingStore = false
    var loadError: String?

    // MARK: - Computed

    var activeMarkers: [Marker] {
        snapshot?.markers ?? []
    }

    var completionPercent: Int {
        let total = snapshot?.markers.count ?? 0
        guard total > 0 else { return 0 }
        let complete = progressByKey.values.filter(\.isComplete).count
        return Int(Double(complete) / Double(total) * 100)
    }

    // MARK: - Actions

    func loadStoreList() async {
        isLoadingStores = true
        defer { isLoadingStores = false }

        do {
            stores = try await APIClient.shared.listStores()
        } catch {
            print("[StoreManager] Failed to load stores: \(error)")
        }
    }

    func openStore(_ store: Store) async {
        activeStore = store
        isLoadingStore = true
        loadError = nil
        snapshot = nil
        pdfData = nil
        progressByKey = [:]

        do {
            // Download snapshot, PDF, and progress in parallel
            async let snapshotTask = APIClient.shared.getSnapshot(scope: store.scope)
            async let pdfTask = APIClient.shared.downloadPDF(scope: store.scope)
            async let progressTask = APIClient.shared.getProgress(scope: store.scope)

            let (snap, pdf, progress) = try await (snapshotTask, pdfTask, progressTask)
            self.snapshot = snap
            self.pdfData = pdf
            self.progressByKey = progress
        } catch {
            loadError = error.localizedDescription
            print("[StoreManager] Failed to open store \(store.scope): \(error)")
        }

        isLoadingStore = false
    }

    func closeStore() {
        activeStore = nil
        snapshot = nil
        pdfData = nil
        progressByKey = [:]
        loadError = nil
    }

    func toggleProgress(deviceKey: String, step: ProgressStep) {
        var current = progressByKey[deviceKey] ?? .empty
        let now = Date().timeIntervalSince1970 * 1000

        switch step {
        case .cableRun:
            current.cableRun.toggle()
        case .installed:
            current.installed.toggle()
        case .switchConnected:
            current.switchConnected.toggle()
        }

        current.updatedAt = now
        progressByKey[deviceKey] = current

        // Fire-and-forget sync to backend
        guard let scope = activeStore?.scope else { return }
        Task {
            do {
                try await APIClient.shared.updateDeviceProgress(
                    scope: scope,
                    deviceKey: deviceKey,
                    progress: current
                )
            } catch {
                print("[StoreManager] Sync failed for \(deviceKey): \(error)")
                // TODO: Queue for offline retry
            }
        }
    }

    /// Get the progress status for a specific device
    func progress(for deviceKey: String) -> DeviceProgress {
        progressByKey[deviceKey] ?? .empty
    }
}

enum ProgressStep: String, CaseIterable {
    case cableRun = "Cable"
    case installed = "Installed"
    case switchConnected = "Switch"
}

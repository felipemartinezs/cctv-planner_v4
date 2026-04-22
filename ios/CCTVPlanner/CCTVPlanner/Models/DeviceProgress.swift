import Foundation

/// Progress state for a single device (3 steps)
struct DeviceProgress: Codable {
    var cableRun: Bool
    var installed: Bool
    var switchConnected: Bool
    var updatedAt: Double

    var isComplete: Bool {
        cableRun && installed && switchConnected
    }

    var stepCount: Int {
        (cableRun ? 1 : 0) + (installed ? 1 : 0) + (switchConnected ? 1 : 0)
    }

    static let empty = DeviceProgress(
        cableRun: false,
        installed: false,
        switchConnected: false,
        updatedAt: 0
    )
}

/// Response from GET /api/operational-projects/{scope}
struct OperationalProjectResponse: Codable {
    let ok: Bool
    let project: OperationalProjectMeta?
    let deviceProgressByKey: [String: DeviceProgress]?
}

struct OperationalProjectMeta: Codable {
    let scope: String
    let title: String
    let markerCount: Int
    let deviceCount: Int
    let createdAt: Double
    let updatedAt: Double
}

/// Response from GET /api/operational-projects/{scope}/summary
struct ProgressSummaryResponse: Codable {
    let ok: Bool
    let scope: String
    let summary: ProgressSummary
}

struct ProgressSummary: Codable {
    let totalTracked: Int
    let totalDevices: Int
    let cableRunDone: Int
    let installedDone: Int
    let switchConnectedDone: Int
    let fullyComplete: Int
    let completionPercent: Int
    let lastUpdated: Double
}

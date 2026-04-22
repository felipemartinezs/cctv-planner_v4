import Foundation

/// Central API client for communicating with the CCTV Planner backend.
/// Handles all REST calls for project library, snapshots, and operational progress.
actor APIClient {
    static let shared = APIClient()

    // MARK: - Configuration

    /// Base URL for the backend. Change this when deploying.
    #if DEBUG
    private let baseURL = "http://localhost:8080"
    #else
    private let baseURL = "https://cctv-planner-491120.uc.r.appspot.com"
    #endif

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        return d
    }()

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        return e
    }()

    // MARK: - Project Library

    /// List all published stores/projects
    func listStores() async throws -> [Store] {
        let url = URL(string: "\(baseURL)/api/project-library")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try decoder.decode(StoreListResponse.self, from: data)
        return response.projects
    }

    /// Download the preprocessed snapshot for a store
    func getSnapshot(scope: String) async throws -> ProjectSnapshot {
        let url = URL(string: "\(baseURL)/api/project-library/\(scope)/snapshot")!
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.snapshotNotAvailable
        }
        return try decoder.decode(ProjectSnapshot.self, from: data)
    }

    /// Download the original PDF file for a store
    func downloadPDF(scope: String) async throws -> Data {
        let url = URL(string: "\(baseURL)/api/project-library/\(scope)/file")!
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.pdfNotAvailable
        }
        return data
    }

    // MARK: - Operational Progress

    /// Get all device progress for a store
    func getProgress(scope: String) async throws -> [String: DeviceProgress] {
        let url = URL(string: "\(baseURL)/api/operational-projects/\(scope)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try decoder.decode(OperationalProjectResponse.self, from: data)
        return response.deviceProgressByKey ?? [:]
    }

    /// Get summary of progress for a store
    func getProgressSummary(scope: String) async throws -> ProgressSummary {
        let url = URL(string: "\(baseURL)/api/operational-projects/\(scope)/summary")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try decoder.decode(ProgressSummaryResponse.self, from: data)
        return response.summary
    }

    /// Update progress for a single device
    func updateDeviceProgress(
        scope: String,
        deviceKey: String,
        progress: DeviceProgress
    ) async throws {
        let url = URL(string: "\(baseURL)/api/operational-projects/\(scope)/devices/\(deviceKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "progress": [
                "cableRun": progress.cableRun,
                "installed": progress.installed,
                "switchConnected": progress.switchConnected,
                "updatedAt": Date().timeIntervalSince1970 * 1000
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.updateFailed
        }
    }

    /// Sync a full snapshot of progress (batch)
    func syncProgressSnapshot(
        scope: String,
        progressByKey: [String: DeviceProgress]
    ) async throws {
        let url = URL(string: "\(baseURL)/api/operational-projects/\(scope)")!
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let progressDict = progressByKey.mapValues { dp -> [String: Any] in
            [
                "cableRun": dp.cableRun,
                "installed": dp.installed,
                "switchConnected": dp.switchConnected,
                "updatedAt": dp.updatedAt
            ]
        }

        let body: [String: Any] = [
            "deviceProgressByKey": progressDict
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.updateFailed
        }
    }
}

enum APIError: LocalizedError {
    case snapshotNotAvailable
    case pdfNotAvailable
    case updateFailed

    var errorDescription: String? {
        switch self {
        case .snapshotNotAvailable:
            return "Project snapshot is not available. It may not have been preprocessed yet."
        case .pdfNotAvailable:
            return "Project PDF is not available."
        case .updateFailed:
            return "Failed to update progress on the server."
        }
    }
}

import Foundation

/// A published project available for field technicians
struct Store: Identifiable, Codable {
    let scope: String
    let title: String
    let storeCode: String
    let city: String
    let region: String
    let sourcePdfName: String
    let pdfAvailable: Bool
    let pdfSizeBytes: Int
    let createdAt: Double
    let updatedAt: Double

    var id: String { scope }

    var displayTitle: String {
        if !storeCode.isEmpty && !city.isEmpty {
            return "\(storeCode) – \(city)"
        }
        return title
    }

    var lastUpdatedDate: Date {
        Date(timeIntervalSince1970: updatedAt / 1000)
    }
}

/// Response from GET /api/project-library
struct StoreListResponse: Codable {
    let ok: Bool
    let projects: [Store]
}

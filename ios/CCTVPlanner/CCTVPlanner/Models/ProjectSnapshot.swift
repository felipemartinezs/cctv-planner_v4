import Foundation

/// Preprocessed snapshot of a project — downloaded once from the backend.
/// Contains all the data needed to render the plan with markers and segments.
struct ProjectSnapshot: Codable {
    let plan: PlanInfo
    let markers: [Marker]
    let records: [DeviceRecord]
    let segmentation: SegmentationData?
}

struct PlanInfo: Codable {
    let width: Double
    let height: Double
    let pageCount: Int?
    let title: String?
}

struct Marker: Identifiable, Codable {
    let id: Int
    let x: Double
    let y: Double
    let label: String
}

struct DeviceRecord: Identifiable, Codable {
    let key: String
    let id: Int?
    let name: String
    let partNumber: String
    let switchName: String
    let switchFamily: String
    let switchSegment: String
    let category: String
    let cables: Int
    let iconDevice: String
    let x: Double?
    let y: Double?
    let hasPosition: Bool

    var stableId: String { key }
}

struct SegmentationData: Codable {
    let labels: [String]
    let gridWidth: Int
    let gridHeight: Int
    let segments: [SegmentSummary]
}

struct SegmentSummary: Identifiable, Codable {
    let label: String
    let deviceCount: Int
    let confirmedCables: Int
    let totalCables: Int
    let switches: [String]

    var id: String { label }
}

import SwiftUI
import PDFKit

/// Main plan view — shows the PDF with PDFKit and overlays device markers with progress.
/// This is the first thing a technician sees when opening a store.
struct PlanView: View {
    @Environment(StoreManager.self) private var storeManager
    @State private var selectedDeviceKey: String?
    @State private var showDeviceSheet = false

    var body: some View {
        ZStack {
            if storeManager.isLoadingStore {
                loadingView
            } else if let error = storeManager.loadError {
                errorView(error)
            } else if let pdfData = storeManager.pdfData {
                planContent(pdfData: pdfData)
            } else {
                ContentUnavailableView(
                    "No Plan Data",
                    systemImage: "doc.questionmark",
                    description: Text("Could not load the plan for this store.")
                )
            }
        }
        .navigationTitle(storeManager.activeStore?.displayTitle ?? "Plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Back") {
                    storeManager.closeStore()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                progressBadge
            }
        }
        .sheet(isPresented: $showDeviceSheet) {
            if let key = selectedDeviceKey {
                DeviceDetailSheet(deviceKey: key)
                    .presentationDetents([.medium])
            }
        }
    }

    // MARK: - Subviews

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading plan...")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("Downloading PDF and project data")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func errorView(_ message: String) -> some View {
        ContentUnavailableView(
            "Load Error",
            systemImage: "exclamationmark.triangle",
            description: Text(message)
        )
    }

    private func planContent(pdfData: Data) -> some View {
        PDFPlanContainer(
            pdfData: pdfData,
            markers: storeManager.activeMarkers,
            snapshot: storeManager.snapshot,
            progressByKey: storeManager.progressByKey,
            onMarkerTapped: { deviceKey in
                selectedDeviceKey = deviceKey
                showDeviceSheet = true
            }
        )
    }

    private var progressBadge: some View {
        let pct = storeManager.completionPercent
        return HStack(spacing: 4) {
            Image(systemName: "chart.bar.fill")
                .font(.caption)
            Text("\(pct)%")
                .font(.caption.bold())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(pct == 100 ? Color.green.opacity(0.2) : Color.blue.opacity(0.2))
        .foregroundStyle(pct == 100 ? .green : .blue)
        .clipShape(Capsule())
    }
}

// MARK: - PDFKit Container

/// Wraps a PDFView with overlay annotations for device markers.
struct PDFPlanContainer: UIViewRepresentable {
    let pdfData: Data
    let markers: [Marker]
    let snapshot: ProjectSnapshot?
    let progressByKey: [String: DeviceProgress]
    let onMarkerTapped: (String) -> Void

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .horizontal
        pdfView.minScaleFactor = pdfView.scaleFactorForSizeToFit
        pdfView.maxScaleFactor = 10.0
        pdfView.backgroundColor = .systemGroupedBackground

        if let document = PDFDocument(data: pdfData) {
            pdfView.document = document
            if let page = document.page(at: 0) {
                addMarkerAnnotations(to: page, pdfView: pdfView, context: context)
            }
        }

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        pdfView.addGestureRecognizer(tap)

        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        guard let page = pdfView.document?.page(at: 0) else { return }
        let annotations = page.annotations

        for annotation in annotations {
            guard let deviceKey = annotation.userName else { continue }
            let progress = progressByKey[deviceKey] ?? .empty
            annotation.color = colorForProgress(progress).withAlphaComponent(0.7)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    // MARK: - Annotations

    private func addMarkerAnnotations(to page: PDFPage, pdfView: PDFView, context: Context) {
        let pageBounds = page.bounds(for: .mediaBox)

        for marker in markers {
            let deviceKey = "id:\(marker.id)"
            let progress = progressByKey[deviceKey] ?? .empty

            // PDF coordinates: origin at bottom-left, marker coords from top-left
            let pdfX = CGFloat(marker.x)
            let pdfY = pageBounds.height - CGFloat(marker.y)
            let size: CGFloat = 12
            let bounds = CGRect(
                x: pdfX - size / 2,
                y: pdfY - size / 2,
                width: size,
                height: size
            )

            let annotation = PDFAnnotation(bounds: bounds, forType: .circle, withProperties: nil)
            annotation.color = colorForProgress(progress).withAlphaComponent(0.7)
            annotation.border = PDFBorder()
            annotation.border?.lineWidth = 1.5
            annotation.userName = deviceKey
            page.addAnnotation(annotation)
        }

        context.coordinator.page = page
        context.coordinator.pageBounds = pageBounds
    }

    private func colorForProgress(_ progress: DeviceProgress) -> UIColor {
        if progress.isComplete {
            return .systemGreen
        }
        if progress.stepCount > 0 {
            return .systemOrange
        }
        return .systemRed
    }

    // MARK: - Coordinator

    class Coordinator: NSObject {
        let parent: PDFPlanContainer
        var page: PDFPage?
        var pageBounds: CGRect = .zero

        init(_ parent: PDFPlanContainer) {
            self.parent = parent
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let pdfView = gesture.view as? PDFView,
                  let page = page else { return }

            let location = gesture.location(in: pdfView)
            let pdfPoint = pdfView.convert(location, to: page)

            let tapRadius: CGFloat = 20
            var nearestKey: String?
            var nearestDist = CGFloat.greatestFiniteMagnitude

            for annotation in page.annotations {
                guard let key = annotation.userName else { continue }
                let center = CGPoint(
                    x: annotation.bounds.midX,
                    y: annotation.bounds.midY
                )
                let dist = hypot(pdfPoint.x - center.x, pdfPoint.y - center.y)
                if dist < tapRadius && dist < nearestDist {
                    nearestDist = dist
                    nearestKey = key
                }
            }

            if let key = nearestKey {
                parent.onMarkerTapped(key)
            }
        }
    }
}

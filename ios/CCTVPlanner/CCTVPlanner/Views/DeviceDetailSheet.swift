import SwiftUI

/// Bottom sheet for viewing and toggling progress on a single device.
struct DeviceDetailSheet: View {
    @Environment(StoreManager.self) private var storeManager
    let deviceKey: String

    private var record: DeviceRecord? {
        storeManager.snapshot?.records.first { $0.key == deviceKey }
    }

    private var marker: Marker? {
        guard let idStr = deviceKey.split(separator: ":").last,
              let id = Int(idStr) else { return nil }
        return storeManager.activeMarkers.first { $0.id == id }
    }

    private var progress: DeviceProgress {
        storeManager.progress(for: deviceKey)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                deviceHeader
                    .padding()

                Divider()

                progressSection
                    .padding()

                Spacer()
            }
            .navigationTitle("Device \(marker?.label ?? deviceKey)")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Header

    private var deviceHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let record = record {
                HStack {
                    Label(record.name, systemImage: "video.fill")
                        .font(.headline)
                    Spacer()
                    statusBadge
                }

                if !record.partNumber.isEmpty {
                    Label(record.partNumber, systemImage: "barcode")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if !record.switchName.isEmpty {
                    Label("Switch: \(record.switchName)", systemImage: "network")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                HStack {
                    Label("Device \(marker?.label ?? "?")", systemImage: "mappin.circle.fill")
                        .font(.headline)
                    Spacer()
                    statusBadge
                }
            }
        }
    }

    private var statusBadge: some View {
        let p = progress
        let text: String
        let color: Color

        if p.isComplete {
            text = "Complete"
            color = .green
        } else if p.stepCount > 0 {
            text = "\(p.stepCount)/3"
            color = .orange
        } else {
            text = "Pending"
            color = .red
        }

        return Text(text)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }

    // MARK: - Progress Section

    private var progressSection: some View {
        VStack(spacing: 12) {
            Text("Installation Progress")
                .font(.subheadline.bold())
                .frame(maxWidth: .infinity, alignment: .leading)

            progressRow(
                step: .cableRun,
                label: "Cable Run",
                icon: "cable.connector",
                isOn: progress.cableRun
            )

            progressRow(
                step: .installed,
                label: "Installed",
                icon: "wrench.and.screwdriver",
                isOn: progress.installed
            )

            progressRow(
                step: .switchConnected,
                label: "Switch Connected",
                icon: "network",
                isOn: progress.switchConnected
            )
        }
    }

    private func progressRow(
        step: ProgressStep,
        label: String,
        icon: String,
        isOn: Bool
    ) -> some View {
        Button {
            storeManager.toggleProgress(deviceKey: deviceKey, step: step)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isOn ? .green : .secondary)
                    .animation(.easeInOut(duration: 0.2), value: isOn)

                Image(systemName: icon)
                    .frame(width: 24)
                    .foregroundStyle(isOn ? .primary : .secondary)

                Text(label)
                    .font(.body)
                    .foregroundStyle(.primary)

                Spacer()
            }
            .padding(12)
            .background(isOn ? Color.green.opacity(0.05) : Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

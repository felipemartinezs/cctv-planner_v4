import SwiftUI

struct StoreListView: View {
    @Environment(StoreManager.self) private var storeManager

    var body: some View {
        List {
            if storeManager.isLoadingStores {
                ProgressView("Loading stores...")
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
            } else if storeManager.stores.isEmpty {
                ContentUnavailableView(
                    "No Stores",
                    systemImage: "building.2",
                    description: Text("No published projects found. Ask management to publish a project.")
                )
                .listRowSeparator(.hidden)
            } else {
                ForEach(storeManager.stores) { store in
                    StoreRow(store: store)
                        .onTapGesture {
                            Task {
                                await storeManager.openStore(store)
                            }
                        }
                }
            }
        }
        .navigationTitle("Stores")
        .refreshable {
            await storeManager.loadStoreList()
        }
        .task {
            if storeManager.stores.isEmpty {
                await storeManager.loadStoreList()
            }
        }
    }
}

struct StoreRow: View {
    let store: Store

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "building.2.fill")
                .font(.title2)
                .foregroundStyle(.blue)
                .frame(width: 40)

            VStack(alignment: .leading, spacing: 4) {
                Text(store.displayTitle)
                    .font(.headline)

                HStack(spacing: 8) {
                    if !store.city.isEmpty {
                        Label(store.city, systemImage: "mappin")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if store.pdfAvailable {
                        Label(formatSize(store.pdfSizeBytes), systemImage: "doc")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Text("Updated \(store.lastUpdatedDate, style: .relative) ago")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func formatSize(_ bytes: Int) -> String {
        let mb = Double(bytes) / (1024 * 1024)
        return String(format: "%.1f MB", mb)
    }
}

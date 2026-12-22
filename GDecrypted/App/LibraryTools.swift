import SwiftUI
import UniformTypeIdentifiers

nonisolated struct LibraryBackup: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let bytes: Data
    init(bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

struct LibraryTools: View {
    @EnvironmentObject private var data: AppData
    @ObservedObject private var device = DeviceWorkflow.shared
    @State private var export = false
    @State private var document: LibraryBackup?
    @State private var duplicates: Set<URL> = []
    @State private var confirmed = false
    @State private var scanning = false
    @State private var cache = URLCache.shared.currentDiskUsage

    private var sizes: [(DownloadRecord, Int64)] {
        data.completedDownloads.map { record in
            let bytes = try? record.fileURL?.resourceValues(forKeys: [.fileSizeKey]).fileSize
            return (record, Int64(bytes ?? 0))
        }
    }

    private func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    var body: some View {
        let rows = sizes
        List {
            Section {
                LabeledContent("Downloads", value: size(rows.reduce(Int64(0)) { $0 + $1.1 }))
                LabeledContent("Cache", value: size(Int64(cache)))
                Button("Clear cache") {
                    URLCache.shared.removeAllCachedResponses()
                    cache = URLCache.shared.currentDiskUsage
                }
                Button("Export backup") { backup() }
            } footer: { Text("Settings and library records only. No accounts or IPA files.") }
            Section("Duplicates") {
                if scanning { ProgressView() }
                else if duplicates.isEmpty { Text("No records") }
                else {
                    ForEach(rows.indices, id: \.self) { index in
                        let item = rows[index].0
                        if let url = item.fileURL, duplicates.contains(url) {
                            LabeledContent(item.appName + " · " + item.version, value: size(rows[index].1))
                        }
                    }
                    Button("Delete duplicates", role: .destructive) { confirmed = true }
                        .disabled(data.isDowngrading || device.busy || data.installationRequest != nil)
                }
            }
            Section("Downloads") {
                ForEach(rows.indices, id: \.self) { index in
                    let item = rows[index].0
                    NavigationLink {
                        PackageDetails(record: item)
                    } label: {
                        LabeledContent(item.appName + " · " + item.version, value: size(rows[index].1))
                    }
                }
            }
        }
        .glassCanvas().navigationTitle("Storage & backup")
        .task(id: rows.map { $0.0.id }) {
            scanning = true
            let files = rows.compactMap { row in row.0.fileURL }
            let found = await Task.detached(priority: .utility) {
                var groups: [Int: [URL]] = [:]
                var extra: Set<URL> = []
                for url in files {
                    guard let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, bytes > 0 else { continue }
                    if groups[bytes, default: []].contains(where: { $0 != url && FileManager.default.contentsEqual(atPath: $0.path, andPath: url.path) }) {
                        extra.insert(url)
                    } else { groups[bytes, default: []].append(url) }
                }
                return extra
            }.value
            if !Task.isCancelled { duplicates = found; scanning = false }
        }
        .confirmationDialog("Remove duplicate copies?", isPresented: $confirmed, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                guard !data.isDowngrading, !device.busy, data.installationRequest == nil else { return }
                Task {
                do {
                    for item in data.completedDownloads {
                        guard let file = item.fileURL, duplicates.contains(file) else { continue }
                        let originals = data.completedDownloads.compactMap(\.fileURL).filter { !duplicates.contains($0) }
                        let identical = await Task.detached(priority: .utility) {
                            originals.contains { FileManager.default.contentsEqual(atPath: $0.path, andPath: file.path) }
                        }.value
                        guard identical, !device.busy, !data.isDowngrading, data.installationRequest == nil else { continue }
                        try data.deleteDownload(item)
                    }
                } catch { show(error) }
                }
            }
        }
        .fileExporter(isPresented: $export, document: document, contentType: .json, defaultFilename: "GDecrypted") {
            if case .failure(let error) = $0 { show(error) }
        }
    }

    private func show(_ error: Error) {
        AppNotice.present(title: "Downloads".localized, body: error.localizedDescription)
    }

    private func backup() {
        let defaults = UserDefaults.standard
        let keys = ["appLanguage","displayMode","autoCleanApp","catalogRegion","catalog.tablet","releaseChecks"]
        var preferences: [String: Any] = [:]
        for key in keys { preferences[key] = defaults.object(forKey: key) }
        let records = data.completedDownloads.map { item in
            ["app": item.appName, "bundle": item.bundleID, "id": item.appID, "version": item.version,
             "build": item.build ?? "", "versionID": item.externalVersionID, "file": item.filename,
             "date": ISO8601DateFormatter().string(from: item.date), "type": item.isDecrypted ? "decrypted" : "normal"]
        }
        do {
            let payload: [String: Any] = ["schema": 1, "settings": preferences, "library": records]
            document = LibraryBackup(bytes: try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]))
            export = true
        } catch { show(error) }
    }
}

struct StoreUpdates: View {
    @EnvironmentObject private var data: AppData
    @State private var items: [ITunesApp] = []
    @State private var busy = true
    @State private var failure = ""

    var body: some View {
        List {
            if busy { ProgressView() }
            else if !failure.isEmpty { Text(failure) }
            else if items.isEmpty { Text("No updates found") }
            ForEach(items) { app in
                Button {
                    data.openAppSelection(app.trackViewUrl, country: data.catalogCountry)
                } label: {
                    LabeledContent(app.trackName, value: app.version ?? "")
                }.disabled(data.isDowngrading || data.storeRequestCount > 0)
            }
        }
        .glassCanvas().navigationTitle("App updates")
        .task(id: data.catalogCountry) { await check() }
        .refreshable { await check() }
    }

    private func check() async {
        busy = true
        failure = ""
        items = []
        defer { busy = false }
        let groups = Dictionary(grouping: data.completedDownloads, by: \.bundleID)
        let ids = groups.keys.filter { !$0.isEmpty }.sorted()
        do {
            var found: [Int: ITunesApp] = [:]
            for offset in stride(from: 0, to: ids.count, by: 20) {
                var query = URLComponents(string: "https://itunes.apple.com/lookup")!
                let batch = ids.dropFirst(offset).prefix(20).joined(separator: ",")
                query.queryItems = [URLQueryItem(name: "bundleId", value: batch), URLQueryItem(name: "country", value: data.catalogCountry)]
                guard let url = query.url else { throw URLError(.badURL) }
                let (bytes, response) = try await URLSession.shared.data(from: url)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                for app in try JSONDecoder().decode(ITunesSearchResponse.self, from: bytes).results {
                    guard let bundle = app.bundleId, let local = groups[bundle], let version = app.version,
                          local.allSatisfy({ version.compare($0.version, options: .numeric) == .orderedDescending }) else { continue }
                    found[app.id] = app
                }
            }
            try Task.checkCancellation()
            items = found.values.sorted { $0.trackName < $1.trackName }
        } catch { if !Task.isCancelled { failure = error.localizedDescription } }
    }
}

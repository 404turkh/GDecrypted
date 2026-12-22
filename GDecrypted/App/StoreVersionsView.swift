import SwiftUI
import Combine
import MapleSAP

private struct VersionSelection: Identifiable { let id: String }

// One worker prevents concurrent Store requests and limits inspection to visible
// rows. Selection has priority; no complete IPA is downloaded to label a row.
@MainActor
private final class VersionLabels: ObservableObject {
    @Published var info: [String: NativePackage.Info] = [:]
    @Published var failures: [String: String] = [:]
    @Published var active: String?
    private var pending: [String] = []
    private var visible: Set<String> = []
    private var worker: Task<Void, Never>?
    func request(_ id: String, app: StoreApp, tool: StoreClient, priority: Bool = false) {
        visible.insert(id)
        guard info[id] == nil, failures[id] == nil else { return }
        if active != id {
            pending.removeAll { $0 == id }
            if priority { pending.insert(id, at: 0) } else { pending.append(id) }
        }
        guard worker == nil else { return }
        worker = Task {
            defer { worker = nil; active = nil }
            while !pending.isEmpty, !Task.isCancelled {
                let next = pending.removeFirst()
                guard visible.contains(next) else { continue }
                active = next
                do {
                    let descriptor = try await tool.descriptor(app: app, version: next)
                    let result = try await Task.detached(priority: .utility) {
                        try NativePackage.inspect(url: descriptor.url, bundle: app.bundleID)
                    }.value
                    try Task.checkCancellation()
                    info[next] = result
                } catch {
                    guard !Task.isCancelled else { return }
                    failures[next] = "Version label unavailable; the downloaded IPA will be checked."
                }
                active = nil
            }
        }
    }
    func hide(_ id: String) { visible.remove(id); pending.removeAll { $0 == id } }
    func stop() { worker?.cancel(); pending.removeAll(); visible.removeAll() }
}

struct StoreVersionsView: View {
    @EnvironmentObject var appData: AppData
    @Environment(\.dismiss) private var dismiss
    @StateObject private var labels = VersionLabels()
    @State private var app: StoreApp?
    @State private var versions: [String] = []
    @State private var latest = ""
    @State private var error = ""
    @State private var loading = true
    @State private var manualID = ""
    @State private var selected: VersionSelection?
    @State private var query = ""
    @State private var expanded = false
    private var matches: [String] {
        guard !query.isEmpty else { return expanded ? versions : Array(versions.prefix(5)) }
        return versions.filter { $0.contains(query) || labels.info[$0]?.version.localizedCaseInsensitiveContains(query) == true }
    }
    @State private var loadAttempt = 0

    private var differentRegion: Bool {
        guard let country = app?.catalogCountry else { return false }
        return country.lowercased() != appData.accountCountry.lowercased()
    }

    @ViewBuilder private var regions: some View {
        if differentRegion, let country = app?.catalogCountry {
            LabeledContent("Catalog region", value: country.uppercased())
            LabeledContent("Account region", value: appData.accountCountry.uppercased())
        }
    }
    var body: some View {
        NavigationStack {
            List {
                if let app {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(app.name).font(.headline)
                            Text(app.bundleID).font(.caption).foregroundStyle(.secondary)
                        }
                        regions
                    }
                }
                if loading {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text((appData.applicationStatus == "Obtaining free app…" ? "Obtaining free app…" : "Finding available versions…").localized)
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                } else if !error.isEmpty {
                    Section {
                        Label(error.localized, systemImage: "exclamationmark.circle")
                            .font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)
                        Button("Try again") { loadAttempt += 1 }
                    }
                } else if let app {
                    Section {
                        TextField("Version or version ID", text: $query)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        ForEach(matches, id: \.self) { id in
                            Button { select(id, app: app) } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(labels.info[id]?.version ?? (id == latest ? "Latest version" : "Older version").localized)
                                            .foregroundStyle(.primary)
                                        Text(verbatim: "ID " + id).font(.caption).foregroundStyle(.secondary)
                                        if id == latest {
                                            Text("Latest").font(.caption.weight(.medium)).foregroundStyle(.primary)
                                                .padding(.horizontal, 8).padding(.vertical, 3)
                                                .background(AppPalette.selection, in: Capsule())

                                        }
                                    }
                                    Spacer(minLength: 8)
                                    if labels.active == id { ProgressView() }
                                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 4)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(GlassRowStyle())
                            .onAppear { if let tool = appData.storeClient { labels.request(id, app: app, tool: tool) } }
                            .onDisappear { if selected?.id != id { labels.hide(id) } }
                        }
                        if versions.count > 5 && query.isEmpty {
                            Button(expanded ? "Less".localized : "More".localized) { expanded.toggle() }
                        }
                        DisclosureGroup("Enter a version ID") {
                            TextField("Version ID", text: $manualID).keyboardType(.numberPad)
                            Button("Choose version") { select(manualID, app: app) }
                                .disabled(manualID.isEmpty || manualID.count > 20 || !manualID.allSatisfy { $0.isASCII && $0.isNumber })
                        }
                    } header: {
                        Text("\(versions.count) available versions")
                    }

                }
            }
            .listStyle(.insetGrouped).scrollContentBackground(.hidden)
            .background(AppPalette.sheet.ignoresSafeArea())
            .refreshable { if !loading { loadAttempt += 1 } }
            .navigationTitle("Choose version")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { labels.stop(); dismiss() } } }
            .appSheet(item: $selected) { choice in
                NavigationStack {
                    Form {
                        Section {
                            Text(app?.name ?? "App".localized).font(.headline)
                            regions
                            if let info = labels.info[choice.id] {
                                Text("Version: \(info.version)")
                                if let build = info.build { Text("Build: \(build)") }
                            } else if let failure = labels.failures[choice.id] { Text(failure.localized).font(.caption) }
                            else { HStack(spacing: 12) { ProgressView(); Text("Checking version…").foregroundStyle(.secondary) } }

                        }
                        Section("Encrypted") {
                            Button { download(choice, install:false) } label: { Label("Download encrypted",systemImage: "arrow.down.circle") }
                            Button { download(choice, install:true) } label: { Label("Download encrypted and install",systemImage: "arrow.down.circle") }
                        }
                        Section("Decrypted") {
                            Button { download(choice, install:false, decrypt:true) } label: { Label("Download decrypted",systemImage:"lock.open") }
                                .disabled(AppGroupDecryption.container() == nil)
                            Button { download(choice, install:true, decrypt:true) } label: { Label("Download decrypted and install",systemImage: "arrow.down.circle") }
                                .disabled(AppGroupDecryption.container() == nil)
                            NavigationLink("Decrypter settings") { DeviceSetupView() }
                        }

                    }
                    .listStyle(.insetGrouped).scrollContentBackground(.hidden)
                    .background(AppPalette.sheet.ignoresSafeArea())
                    .navigationTitle("Download")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { selected = nil } } }
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(32)
            }
            .onDisappear { if selected == nil { labels.stop() } }
            .task(id: loadAttempt) {
                loading = true; error = ""
                guard let tool = appData.storeClient else { loading = false; return }

                do {
                    let resolved = try await tool.lookup(appData.appLink, country: appData.selectedCatalogCountry)
                    app = resolved; appData.appBundleID = resolved.bundleID
                    let descriptor = try await tool.descriptor(app: resolved)
                    try Task.checkCancellation()
                    latest = descriptor.externalVersionID; versions = descriptor.availableVersionIDs
                } catch {
                    guard !Task.isCancelled else { return }

                    self.error = (error as? StoreError)?.localizedDescription ?? "Store lookup failed. Please try again."
                    appData.applicationStatus = "Could not load versions."
                    appData.applicationIcon = "exclamationmark.circle"
                }
                loading = false
            }
        }
    }
    private func download(_ choice: VersionSelection, install: Bool, decrypt: Bool = false) {
        guard let app, let tool = appData.storeClient else { return }
        let expected = labels.info[choice.id]?.version
        labels.stop()
        selected = nil
        Task {
            await labels.finish()
            appData.download(app: app, version: choice.id, tool: tool,
                expectedVersion: expected, installWhenReady: install, decryptWhenReady: decrypt)
            appData.selectedTab = .downloads
            dismiss()
        }
    }
    private func select(_ id: String, app: StoreApp) {
        selected = VersionSelection(id: id)
        if let tool = appData.storeClient { labels.request(id, app: app, tool: tool, priority: true) }
    }
}
private extension VersionLabels {
    func finish() async { await worker?.value }
}

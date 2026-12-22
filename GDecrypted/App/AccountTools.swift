import SwiftUI
import CryptoKit
import MapleSAP

extension AppData {
    func profileKey(_ account: StoreAccount) -> String {
        Data(SHA256.hash(data: Data(account.dsid.utf8))).base64EncodedString()
    }

    private func vault(_ id: String) -> KeychainStoreAccount {
        KeychainStoreAccount(service: "com.5gokturk.gdecrypted.profile." + id)
    }

    private var profileIDs: [String] {
        get { UserDefaults.standard.stringArray(forKey: "profileIDs") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "profileIDs") }
    }

    var canSwitch: Bool {
        !isAuthenticating && storeTask == nil && storeRequestCount == 0 && !showStoreVersions &&
        !DeviceWorkflow.shared.busy && queue.isEmpty && installationRequest == nil
    }

    func reloadProfiles() {
        var rows: [String: String] = [:]
        for id in profileIDs {
            if let account = try? vault(id).load(), account.dsid != storeClient?.account.dsid { rows[id] = account.email }
        }
        profiles = rows
    }

    func forgetProfile(_ id: String) {
        guard profileIDs.contains(id) else { return }
        do {
            try vault(id).clear()
            profileIDs.removeAll { $0 == id }
            UserDefaults.standard.removeObject(forKey: "purchases." + id)
            UserDefaults.standard.removeObject(forKey: "owned." + id)
            profiles[id] = nil
        } catch { AppNotice.present(title: "Account".localized, body: error.localizedDescription) }
    }

    func switchProfile(_ id: String?) {
        guard canSwitch else { return }
        do {
            let target = try id.flatMap { try vault($0).load() }
            guard id == nil || target != nil else { throw CocoaError(.fileNoSuchFile) }
            try target?.validate(identity: KeychainMachineIdentity.loadOrCreate())
            if let current = storeClient?.account {
                let key = profileKey(current)
                try vault(key).save(current)
                if !profileIDs.contains(key) { profileIDs.append(key) }
            }
            try KeychainKBSync().clear()
            if let target { try KeychainStoreAccount().save(target) } else { try KeychainStoreAccount().clear() }
            cancelAppleLogin()
            storeClient?.close()
            storeClient = nil
            isAuthenticated = false
            signInForm.cancel(clearEmail: true)
            openVersionsAfterLogin = false
            selectedCatalogCountry = nil
            if let target { applyStoreAccount(target, restored: true) } else { reloadProfiles() }
        } catch { AppNotice.present(title: "Account".localized, body: error.localizedDescription) }
    }

    func trackLicense(_ app: StoreApp, _ account: StoreAccount) {
        let key = "owned." + profileKey(account)
        var items = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        guard items[app.id] != app.name else { return }
        items[app.id] = app.name
        UserDefaults.standard.set(items, forKey: key)
    }

    func advanceQueue() {
        guard storeTask == nil, !showStoreVersions, storeRequestCount == 0, !DeviceWorkflow.shared.busy,
              installationRequest == nil, let tool = storeClient, let next = queue.first else { return }
        queue.removeFirst()
        activeDownloadName = next.trackName
        isDowngrading = true
        downgradeProgress = 0
        applicationStatus = "Preparing download"
        storeTask = Task {
            do {
                let country = URL(string: next.trackViewUrl)?.pathComponents.dropFirst().first
                let app = try await tool.lookup(next.trackViewUrl, country: country)
                try Task.checkCancellation()
                storeTask = nil
                download(app: app, version: "", tool: tool)
            } catch {
                storeTask = nil
                isDowngrading = false
                if !Task.isCancelled { AppNotice.present(title: next.trackName, body: error.localizedDescription) }
                advanceQueue()
            }
        }
    }
}

struct PurchaseList: View {
    @EnvironmentObject private var data: AppData
    @State private var query = ""
    @State private var selecting = false
    @State private var selection = Set<String>()
    @State private var preview: ITunesApp?
    @State private var catalog: [String: ITunesApp] = [:]
    @State private var unavailable = Set<String>()
    @State private var missingOnly = false
    @State private var failed = false
    @State private var months = 0
    @State private var syncing = false
    @State private var problem = ""
    @State private var history: [String: PurchaseRecord] = [:]
    @State private var revision = 0
    private var cacheKey: String {
        guard let account = data.storeClient?.account else { return "" }
        return "purchases." + data.profileKey(account)
    }
    private func sync() async {
        guard !syncing, let client = data.storeClient, !cacheKey.isEmpty else { return }
        let key = cacheKey
        syncing = true
        problem = ""
        data.storeRequestCount += 1
        defer { syncing = false; data.storeRequestCount -= 1 }
        do {
            let records = try await client.purchases()
            try Task.checkCancellation()
            guard key == cacheKey else { return }
            let bytes = try JSONEncoder().encode(records)
            UserDefaults.standard.set(bytes, forKey: key)
            history = records
            revision += 1
        } catch {
            if !Task.isCancelled { problem = error.localizedDescription }
        }
    }

    private var items: [String: String] {
        guard let account = data.storeClient?.account else { return [:] }
        let local = UserDefaults.standard.dictionary(forKey: "owned." + data.profileKey(account)) as? [String: String] ?? [:]
        return local.merging(history.mapValues { $0.name }) { _, synced in synced }
    }

    var body: some View {
        let rows = items
        let ids = matchingIDs(rows)
        let requestID = "\(cacheKey)-\(revision)-\(rows.count)"
        purchaseList(rows, ids)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    purchaseMenu(rows, ids)
                }
            }
            .catalogDestination($preview) { app in
                data.openAppSelection(String(app.id), country: data.accountCountry)
            }
            .refreshable { if data.canSwitch { await sync() } }
            .onChange(of: cacheKey) { _ in resetAccount() }
            .task(id: cacheKey) { restoreHistory() }
            .task(id: requestID) { await loadCatalog(rows) }
    }

    private func purchaseList(_ rows: [String: String], _ ids: [String]) -> some View {
        List {
            if !data.isAuthenticated {
                Button("Sign in") { data.selectedTab = .account }
            } else {
                purchaseFilters
                purchaseSection(rows, ids)
            }
        }
        .glassCanvas().navigationTitle("Purchased")
        .searchable(text: $query, prompt: "Search purchases or App ID")
    }

    @ViewBuilder private var purchaseFilters: some View {
        Picker("Purchased", selection: $months) {
            Text("All").tag(0)
            Text("1 month").tag(1)
            Text("6 months").tag(6)
            Text("1 year").tag(12)
        }.pickerStyle(.segmented).listRowBackground(Color.clear)
        if syncing { ProgressView("Sync full purchase history") }
        if !problem.isEmpty { Text(problem).foregroundStyle(.secondary) }
        if failed { Text("Could not search App Store. Check your connection and try again.") }
    }

    private func purchaseSection(_ rows: [String: String], _ ids: [String]) -> some View {
        Section {
            if ids.isEmpty { Text("No records").foregroundStyle(.secondary) }
            ForEach(ids, id: \.self) { id in
                row(id, rows[id] ?? id)
            }
        } header: {
            HStack {
                Text(String(ids.count)).monospacedDigit()
                Spacer()
                Button(selecting ? "Done".localized : "Select".localized) {
                    selection.removeAll()
                    selecting.toggle()
                }
            }.textCase(nil)
        }
    }

    private func purchaseMenu(_ rows: [String: String], _ ids: [String]) -> some View {
        Menu {
            Button("Sync full purchase history") { Task { await sync() } }
                .disabled(syncing || !data.canSwitch || !data.isAuthenticated)
            Link("Apple purchase history", destination: URL(string: "https://reportaproblem.apple.com/")!)
            Toggle("Unavailable in this region", isOn: $missingOnly)
            ShareLink(item: table(rows, ids), subject: Text("Purchased")) { Label("Export table", systemImage: "tablecells") }
                .disabled(ids.isEmpty)
        } label: { Image(systemName: "ellipsis.circle") }
    }

    private func resetAccount() {
        catalog = [:]
        selection.removeAll()
        preview = nil
        problem = ""
    }

    private func restoreHistory() {
        history = [:]
        if let saved = UserDefaults.standard.data(forKey: cacheKey) {
            history = (try? JSONDecoder().decode([String: PurchaseRecord].self, from: saved)) ?? [:]
        }
        revision += 1
    }

    private func loadCatalog(_ rows: [String: String]) async {
        guard !Task.isCancelled else { return }
        selection.removeAll()
        catalog = [:]
        unavailable = []
        missingOnly = false
        selecting = false
        failed = false
        let keys = rows.keys.compactMap { Int($0) }
        for start in stride(from: 0, to: keys.count, by: 50) {
            let batch = keys.dropFirst(start).prefix(50).map { String($0) }
            guard let url = URL(string: "https://itunes.apple.com/lookup?country=\(data.accountCountry)&id=\(batch.joined(separator: ","))&limit=50") else { continue }
            do {
                let (bytes, response) = try await URLSession.shared.data(from: url)
                try Task.checkCancellation()
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                let result = try JSONDecoder().decode(ITunesSearchResponse.self, from: bytes)
                for app in result.results { catalog[String(app.id)] = app }
                unavailable.formUnion(batch.filter { catalog[$0] == nil })
            } catch {
                if Task.isCancelled { return }
                failed = true
            }
        }
    }

    private func matchingIDs(_ rows: [String: String]) -> [String] {
        let cutoff = Calendar.current.date(byAdding: .month, value: -months, to: Date()) ?? Date()
        return rows.keys.filter { id in
            if months > 0 && (history[id]?.date ?? .distantPast) < cutoff { return false }
            if missingOnly && !unavailable.contains(id) { return false }
            return query.isEmpty || id.contains(query) || rows[id]?.localizedCaseInsensitiveContains(query) == true
        }.sorted { a, b in
            let left = history[a]?.date ?? .distantPast
            let right = history[b]?.date ?? .distantPast
            return left == right ? (rows[a] ?? "") < (rows[b] ?? "") : left > right
        }
    }

    private func row(_ id: String, _ name: String) -> some View {
        HStack(spacing: 14) {
            Button {
                if selecting {
                    if !selection.insert(id).inserted { selection.remove(id) }
                } else if let app = catalog[id] { preview = app }
                else { data.openAppSelection(id, country: data.accountCountry) }
            } label: {
                HStack(spacing: 14) {
                    if selecting { Image(systemName: selection.contains(id) ? "checkmark.circle.fill" : "circle") }
                    AsyncImage(url: catalog[id].flatMap { URL(string: $0.artworkUrl100) }) { image in
                        image.resizable()
                    } placeholder: { Image(systemName: "app").font(.title).foregroundStyle(.secondary) }
                    .frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(name).font(.body.weight(.medium))
                        if let date = history[id]?.date {
                            Text(date, style: .date).font(.subheadline).foregroundStyle(.secondary)
                        } else { Text(verbatim: "ID " + id).font(.subheadline).foregroundStyle(.secondary) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            if !selecting {
                Button { data.openAppSelection(id, country: data.accountCountry) } label: {
                    Image(systemName: "icloud.and.arrow.down").frame(width: 44, height: 44)
                }.disabled(data.isDowngrading || data.storeRequestCount > 0)
            }
        }.buttonStyle(.plain).padding(.vertical, 7)
    }

    private func table(_ rows: [String: String], _ ids: [String]) -> String {
        ids.filter { selection.isEmpty || selection.contains($0) }.map { id in
            let name = (rows[id] ?? "").components(separatedBy: .whitespacesAndNewlines).joined(separator: " ")
            return id + "\t" + ("=+-@".contains(name.first ?? " ") ? "'" : "") + name
        }.joined(separator: "\n")
    }
}

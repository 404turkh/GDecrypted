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
            if let account = try? vault(id).load(), account.dsid != ipaTool?.account.dsid { rows[id] = account.email }
        }
        profiles = rows
    }

    func forgetProfile(_ id: String) {
        guard profileIDs.contains(id) else { return }
        do {
            try vault(id).clear()
            profileIDs.removeAll { $0 == id }
            profiles[id] = nil
        } catch { AppNotice.present(title: "Account".localized, body: error.localizedDescription) }
    }

    func switchProfile(_ id: String?) {
        guard canSwitch else { return }
        do {
            let target = try id.flatMap { try vault($0).load() }
            guard id == nil || target != nil else { throw CocoaError(.fileNoSuchFile) }
            try target?.validate(identity: KeychainMachineIdentity.loadOrCreate())
            if let current = ipaTool?.account {
                let key = profileKey(current)
                try vault(key).save(current)
                if !profileIDs.contains(key) { profileIDs.append(key) }
            }
            try KeychainKBSync().clear()
            if let target { try KeychainStoreAccount().save(target) } else { try KeychainStoreAccount().clear() }
            cancelAppleLogin()
            ipaTool?.close()
            ipaTool = nil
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
              installationRequest == nil, let tool = ipaTool, let next = queue.first else { return }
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
    private var items: [String: String] {
        guard let account = data.ipaTool?.account else { return [:] }
        return UserDefaults.standard.dictionary(forKey: "owned." + data.profileKey(account)) as? [String: String] ?? [:]
    }

    var body: some View {
        let rows = items
        List {
            Link(destination: URL(string: "https://reportaproblem.apple.com/")!) {
                Label("Apple purchase history", systemImage: "arrow.up.right.square")
            }
            Section("Verified on this device") {
                if rows.isEmpty { Text("No records").foregroundStyle(.secondary) }
                ForEach(rows.keys.sorted { (rows[$0] ?? "") < (rows[$1] ?? "") }, id: \.self) { id in
                    Button(rows[id] ?? id) { data.openAppSelection(id, country: data.accountCountry) }
                        .disabled(data.isDowngrading || data.storeRequestCount > 0)
                }
            }
        }.glassCanvas().navigationTitle("Purchased")
    }
}

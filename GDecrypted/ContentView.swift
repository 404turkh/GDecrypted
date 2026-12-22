import SwiftUI
import MapleSAP

struct ContentView: View {
    @EnvironmentObject var appData: AppData
    @StateObject private var device = DeviceWorkflow.shared
    @State private var previousAccount: String?
    @State private var showLogin = false
    @State private var switched: String?
    @State private var confirmLogout = false

    @Environment(\.horizontalSizeClass) private var width

    @ViewBuilder private var navigation: some View {
        if width == .regular {
            sidebar
        } else {
            compactTabs
        }
    }

    private var sidebar: some View {
        NavigationSplitView {
            List(selection: Binding<AppTab?>(
                get: { appData.selectedTab },
                set: { if let tab = $0 { appData.selectedTab = tab } }
            )) {
                Section {
                    ForEach(AppTab.destinations, id: \.self) { tab in
                        tab.label.foregroundStyle(AppPalette.accent).tag(tab)
                    }
                }
            }
            .listStyle(.sidebar)
            .tint(AppPalette.accent)
            .navigationTitle(Text(verbatim: "GDecrypted"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
        } detail: {
            Group {
                switch appData.selectedTab {
                case .purchased: NavigationStack { PurchaseList() }
                case .downloads: DownloadedAppsView(embedded: true)
                case .search: AppSearchView(embedded: true)
                case .account: account
                }
            }
            .id(appData.selectedTab)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppPalette.canvas)
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var compactTabs: some View {
        TabView(selection: $appData.selectedTab) {
            AppSearchView(embedded: true)
                .tabItem { AppTab.search.label }.tag(AppTab.search)
            DownloadedAppsView(embedded: true)
                .tabItem { AppTab.downloads.label }.tag(AppTab.downloads)
            NavigationStack { PurchaseList() }
                .tabItem { AppTab.purchased.label }.tag(AppTab.purchased)
            account
                .tabItem { AppTab.account.label }.tag(AppTab.account)
        }
        .tint(AppPalette.accent)
    }

    var body: some View {
        navigation
        .onChange(of: appData.selectedTab) { _ in
            UISelectionFeedbackGenerator().selectionChanged()
        }
        .alert("Could not finish", isPresented:Binding(get:{ !device.setupVisible && !device.installationSetupNeeded && device.signingReview == nil && !device.errorMessage.isEmpty },set:{ if !$0 { device.errorMessage = "" } })) {
            Button("OK") { device.errorMessage = "" }
        } message: { Text(device.errorMessage) }
        .appSheet(isPresented:$device.installationSetupNeeded,onDismiss:{ device.installationSetupDismissed() }) {
            NavigationStack { SigningSettingsView().toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { device.installationSetupNeeded = false } } } }
        }
        .appSheet(item:$device.signingReview,onDismiss:{ device.signingReviewDismissed() }) { SigningReviewView(review:$0) }
        .appSheet(item:$device.signedInstallation) { artifact in
            OTAInstallationView(record:artifact.record,startImmediately:true,source:artifact.source,cleanup:artifact.workspace)
        }
        .appSheet(isPresented: $appData.showStoreVersions) { StoreVersionsView() }
        .appSheet(item: $appData.downloadReady) { DownloadReadyView(record: $0) }
        .appSheet(item: $appData.installationRequest) { OTAInstallationView(record: $0, startImmediately: true) }
        .onAppear { appData.restoreStoreAccount(); appData.restoreDownloadedIPA() }
        .appSheet(isPresented: $appData.openVersionsAfterLogin, onDismiss: {
            if appData.isAuthenticated {
                appData.openAppSelection(appData.appLink, country: appData.selectedCatalogCountry)
            }
        }) {
            NavigationStack {
                LoginPanel(modal: true)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { appData.openVersionsAfterLogin = false }
                        }
                    }
            }.tint(AppPalette.accent)
        }
    }

    private var displayName: String {
        let name = appData.storeClient?.account.name ?? ""
        return name.isEmpty ? appData.appleId : name
    }

    private var account: some View {
        NavigationStack {
            List {
                Section {
                    if appData.isAuthenticated {
                        HStack(spacing: 14) {
                            Text(String(displayName.prefix(1)).uppercased()).font(.title.bold())
                                .frame(width: 60, height: 60).background(AppPalette.selection, in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(displayName).font(.headline)
                                if displayName != appData.appleId {
                                    Text(appData.appleId).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Text("Account region".localized + " · " + appData.accountCountry.uppercased())
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }.padding(.vertical, 10)
                    } else {
                        NavigationLink {
                            LoginPanel()
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "person.fill").font(.system(size: 28)).foregroundStyle(.secondary)
                                    .frame(width: 60, height: 60).background(AppPalette.selection, in: Circle())
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Sign in to your Apple Account").font(.title3.bold())
                                    Text("Sign in to choose and download App Store versions.")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                            }.padding(.vertical, 10)
                        }
                    }
                }.listRowBackground(AppPalette.panel)
                if appData.isAuthenticated || !appData.profiles.isEmpty {
                    Section {
                        if appData.isAuthenticated {
                            HStack {
                                Label(appData.appleId, systemImage: "person.crop.circle")
                                Spacer()
                                Image(systemName: "checkmark")
                            }.padding(.vertical, 9)
                            .swipeActions { Button("Sign out", role: .destructive) { confirmLogout = true } }
                        }
                        ForEach(appData.profiles.keys.sorted(), id: \.self) { id in
                            Button {
                                let email = appData.profiles[id]
                                appData.switchProfile(id)
                                if appData.isAuthenticated && appData.appleId == email { switched = email }
                            } label: { Label(appData.profiles[id] ?? id, systemImage: "person.crop.circle") }
                            .swipeActions { Button("Remove", role: .destructive) { appData.forgetProfile(id) } }
                        }
                        Button {
                            if let account = appData.storeClient?.account {
                                previousAccount = appData.profileKey(account)
                                appData.switchProfile(nil)
                            }
                            showLogin = !appData.isAuthenticated
                        } label: { Label("Add account", systemImage: "plus") }
                    } header: { Text("Accounts").textCase(nil) }
                    .disabled(!appData.canSwitch).listRowBackground(AppPalette.panel)
                }
                Section {
                    NavigationLink { DeviceAppsPage() } label: { Label("Apps on this device", systemImage: "iphone") }
                    NavigationLink { TransferPage() } label: { Label("Wi-Fi transfer", systemImage: "square.and.arrow.down") }
                    NavigationLink { BetaAccess() } label: {
                        Label("TestFlight", systemImage: "airplane")
                    }
                    NavigationLink { SettingsView() } label: { Label("Settings", systemImage: "gearshape") }
                }.listRowBackground(AppPalette.panel)
                if appData.isAuthenticated {
                    Section {
                        Button("Sign out", role: .destructive) { confirmLogout = true }
                            .frame(maxWidth: .infinity).disabled(!appData.canSwitch)
                    }.listRowBackground(AppPalette.panel)
                }
            }
            .glassCanvas().navigationTitle("Account").navigationBarTitleDisplayMode(.large)
            .navigationDestination(isPresented: $showLogin) { LoginPanel() }
            .onChange(of: showLogin) { showing in
                guard !showing else { return }
                if !appData.isAuthenticated, let previousAccount { appData.switchProfile(previousAccount) }
                previousAccount = nil
            }
            .overlay(alignment: .top) {
                if let switched {
                    Label(switched, systemImage: "checkmark.circle.fill")
                        .padding().background(.regularMaterial, in: Capsule())
                        .task(id: switched) {
                            try? await Task.sleep(for: .seconds(2))
                            if !Task.isCancelled { self.switched = nil }
                        }
                }
            }
            .alert("Sign out of Apple account?", isPresented: $confirmLogout) {
                Button("Sign out", role: .destructive) { appData.logoutStoreAccount() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Downloaded IPAs will stay on this device.") }
        }
    }
}

private extension AppTab {
    static var destinations: [AppTab] { [.search, .downloads, .purchased, .account] }
    @MainActor @ViewBuilder var label: some View {
        switch self {
        case .search: Label("App Store", systemImage: "magnifyingglass")
        case .downloads: Label("Downloads", systemImage: "arrow.down.circle.fill")
        case .purchased: Label("Purchased", systemImage: "bag.fill")
        case .account: Label("Account", systemImage: "person.crop.circle.fill")
        }
    }
}

private struct BetaAccess: View {
    @EnvironmentObject private var data: AppData
    @Environment(\.openURL) private var openURL
    @State private var account = false
    @State private var invitation = ""
    @State private var showInvitation = false
    @State private var openFailed = false
    @FocusState private var editing: Bool

    private var destination: URL? {
        let value = invitation.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = "https://testflight.apple.com/join/"
        let code: String
        if value.hasPrefix(prefix) {
            guard let parts = URLComponents(string: value) else { return nil }
            let pieces = parts.path.split(separator: "/")
            guard pieces.count == 2, pieces[0] == "join" else { return nil }
            code = String(pieces[1])
        } else { code = value }
        guard (6...32).contains(code.count), code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return URL(string: prefix + code)
    }

    private func openBeta(_ url: URL) {
        openURL(url) { accepted in
            if !accepted { openFailed = true }
        }
    }

    var body: some View {
        List {
            VStack(spacing: 14) {
                Image(systemName: "airplane").font(.system(size: 42)).foregroundStyle(.secondary)
                Text("Connect to TestFlight").font(.title3.bold())
                Text("Open TestFlight to verify your Apple Account and manage beta apps.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button {
                    openURL(URL(string: "itms-beta://")!) { accepted in
                        if !accepted { openBeta(URL(string: "https://apps.apple.com/app/id899247664")!) }
                    }
                } label: {
                    Text("Open TestFlight").font(.subheadline.bold())
                        .padding(.horizontal, 16).padding(.vertical, 6)
                        .background(.quaternary, in: Capsule())
                }.buttonStyle(.plain).padding(.top, 4)
            }
            .multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 228)
            .listRowBackground(AppPalette.panel)
            if showInvitation || !invitation.isEmpty {
                Section("Open beta invitation") {
                    TextField("Invitation link or public code", text: $invitation)
                        .focused($editing).textInputAutocapitalization(.never)
                        .autocorrectionDisabled().keyboardType(.URL)
                        .onSubmit { if let destination { openBeta(destination) } }
                    if let destination {
                        Button("Open invitation") { openBeta(destination) }
                    } else if !invitation.isEmpty {
                        Text("Invalid invitation link").foregroundStyle(.secondary)
                    }
                    Link("Get TestFlight", destination: URL(string: "https://apps.apple.com/app/id899247664")!)
                }
            }
        }.glassCanvas().navigationTitle("TestFlight").navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { account = true } label: {
                    BetaAvatar(name: data.isAuthenticated ? data.betaName : "", size: 32)
                }.accessibilityLabel("Account")
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showInvitation.toggle()
                    if showInvitation { editing = true } else { invitation = "" }
                } label: { Label("Open beta invitation", systemImage: "link") }
            }
        }
        .alert("Could not open TestFlight", isPresented: $openFailed) {
            Button("OK", role: .cancel) {}
        }
        .appSheet(isPresented: $account) { BetaAccounts() }
    }
}

private extension AppData {
    var betaName: String {
        let name = storeClient?.account.name ?? ""
        return name.isEmpty ? appleId : name
    }
}

private struct BetaAvatar: View {
    let name: String
    let size: CGFloat
    var body: some View {
        Group {
            if name.isEmpty { Image(systemName: "person.fill") }
            else { Text(verbatim: String(name.prefix(1)).uppercased()) }
        }.font(.system(size: size * 0.44, weight: .semibold)).foregroundStyle(.white)
            .frame(width: size, height: size).background(Color.gray.gradient, in: Circle())
    }
}

private struct BetaAccounts: View {
    @EnvironmentObject private var data: AppData
    @Environment(\.dismiss) private var dismiss
    @State private var previous: String?
    @State private var login = false
    @State private var chooseProfile = false

    private func authenticate(recheck: Bool = false) {
        guard data.canSwitch else { return }
        let email = data.appleId
        if let current = data.storeClient?.account {
            previous = data.profileKey(current)
            data.switchProfile(nil)
        }
        guard !data.isAuthenticated else { previous = nil; return }
        data.appleId = recheck ? email : ""
        login = true
    }

    private func row(_ name: String, _ email: String, large: Bool) -> some View {
        HStack(spacing: 12) {
            BetaAvatar(name: name, size: large ? 52 : 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: name).font(large ? .headline : .body)
                if !email.isEmpty && email != name { Text(verbatim: email).font(.caption).foregroundStyle(.secondary) }
            }
        }.padding(.vertical, large ? 9 : 4)
    }

    var body: some View {
        NavigationStack {
            List {
                if data.isAuthenticated {
                    Section { row(data.betaName, data.appleId, large: true) }
                }
                Section {
                    if data.isAuthenticated {
                        HStack {
                            row(data.betaName, data.appleId, large: false)
                            Spacer()
                            Image(systemName: "checkmark").font(.title3)
                        }
                    }
                    ForEach(data.profiles.keys.sorted(), id: \.self) { id in
                        Button { data.switchProfile(id) } label: {
                            row(data.profiles[id] ?? "", "", large: false)
                        }
                    }
                    Button { authenticate() } label: { Label("Add Apple Account", systemImage: "plus") }
                    Button { data.reloadProfiles(); chooseProfile = true } label: {
                        Label("Use Another Apple Account", systemImage: "person.badge.key")
                    }
                } header: { Text("Switch Account").textCase(nil).font(.headline) } footer: { Text("Account changes apply to GDecrypted. Manage the TestFlight account in TestFlight.") }
                .disabled(!data.canSwitch)
                Section {
                    NavigationLink { InstallationOptions() } label: {
                        Label("Installation settings", systemImage: "square.and.arrow.down")
                    }
                    NavigationLink { BetaDiagnostics() } label: {
                        Label("Network & Diagnostics", systemImage: "antenna.radiowaves.left.and.right")
                    }
                    Button { authenticate(recheck: true) } label: {
                        Label("Re-verify Current Account", systemImage: "lock.rotation")
                    }.disabled(!data.canSwitch || !data.isAuthenticated)
                } header: { Text("Settings & Diagnostics").textCase(nil).font(.headline) }
            }
            .glassCanvas().navigationTitle("Account").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Switch Account", isPresented: $chooseProfile) {
                ForEach(data.profiles.keys.sorted(), id: \.self) { id in
                    Button(data.profiles[id] ?? id) { data.switchProfile(id) }
                }
                Button("Add Apple Account") { authenticate() }
                Button("Cancel", role: .cancel) {}
            }
            .navigationDestination(isPresented: $login) { LoginPanel(modal: true) }
            .onChange(of: login) { visible in
                if !visible { restoreIfNeeded() }
            }
        }
        .interactiveDismissDisabled(login)
        .onDisappear { restoreIfNeeded() }
        .tint(AppPalette.accent)
    }

    private func restoreIfNeeded() {
        if !data.isAuthenticated, let previous { data.switchProfile(previous) }
        previous = nil
    }
}

private struct BetaDiagnostics: View {
    @State private var run = 0
    @State private var result: String?
    var body: some View {
        List {
            Section("testflight.apple.com") {
                if let result { Text(result) } else { ProgressView() }
                Button("Check connection") { run += 1 }.disabled(result == nil)
            }
        }.glassCanvas().navigationTitle("Network & Diagnostics").navigationBarTitleDisplayMode(.inline)
        .task(id: run) {
            result = nil
            var request = URLRequest(url: URL(string: "https://testflight.apple.com/")!, timeoutInterval: 12)
            request.httpMethod = "HEAD"
            let session = URLSession(configuration: .ephemeral)
            defer { session.invalidateAndCancel() }
            do {
                let (_, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                let message = HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
                result = "HTTP \(http.statusCode) · \(message)"
            } catch { if !Task.isCancelled { result = error.localizedDescription } }
        }
    }
}

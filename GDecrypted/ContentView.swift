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
        .sheet(isPresented:$device.installationSetupNeeded,onDismiss:{ device.installationSetupDismissed() }) {
            NavigationStack { SigningSettingsView().toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { device.installationSetupNeeded = false } } } }
        }
        .sheet(item:$device.signingReview,onDismiss:{ device.signingReviewDismissed() }) { SigningReviewView(review:$0) }
        .sheet(item:$device.signedInstallation) { artifact in
            OTAInstallationView(record:artifact.record,startImmediately:true,source:artifact.source,cleanup:artifact.workspace)
        }
        .sheet(isPresented: $appData.showStoreVersions) { StoreVersionsView() }
        .sheet(item: $appData.downloadReady) { DownloadReadyView(record: $0) }
        .sheet(item: $appData.installationRequest) { OTAInstallationView(record: $0, startImmediately: true) }
        .onAppear { appData.restoreStoreAccount(); appData.restoreDownloadedIPA() }
        .sheet(isPresented: $appData.openVersionsAfterLogin, onDismiss: {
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
    @State private var invitation = ""
    private var destination: URL? {
        let value = invitation.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = "https://testflight.apple.com/join/"
        let code = value.hasPrefix(prefix) ? String(value.dropFirst(prefix.count)) : value
        guard (6...32).contains(code.count), code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return URL(string: prefix + code)
    }

    var body: some View {
        List {
            VStack(spacing: 16) {
                Image(systemName: "airplane").font(.system(size: 42)).foregroundStyle(.secondary)
                Text("Open beta invitation").font(.title3.bold())
                TextField("Invitation link or public code", text: $invitation)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    .textFieldStyle(.roundedBorder).frame(maxWidth: 460)
                if let destination {
                    Link("Open invitation", destination: destination).buttonStyle(.borderedProminent)
                } else if !invitation.isEmpty {
                    Text("Invalid invitation link").foregroundStyle(.secondary)
                }
                Link("Get TestFlight", destination: URL(string: "https://apps.apple.com/app/id899247664")!)
            }.frame(maxWidth: .infinity).padding(.vertical, 28).listRowBackground(AppPalette.panel)
        }.glassCanvas().navigationTitle("TestFlight")
    }
}

import SwiftUI
import MapleSAP

struct ContentView: View {
    @EnvironmentObject var appData: AppData
    @StateObject private var device = DeviceWorkflow.shared
    @State private var accountCollapsed = false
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
                        tab.label.tag(tab)
                    }
                }
            }
            .listStyle(.sidebar)
            .tint(Color.primary)
            .navigationTitle(Text(verbatim: "GDecrypted"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
        } detail: {
            Group {
                switch appData.selectedTab {
                case .home: AppSearchView(embedded: true, dashboard: true)
                case .downloads: DownloadedAppsView(embedded: true)
                case .search: AppSearchView(embedded: true)
                case .account: account
                case .settings: SettingsView(embedded: true)
                }
            }
            .id(appData.selectedTab)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppPalette.canvas)
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var compactTabs: some View {
        TabView(selection: Binding<AppTab>(
            get: { appData.selectedTab == .search ? .home : appData.selectedTab },
            set: { appData.selectedTab = $0 }
        )) {
            AppSearchView(embedded: true, dashboard: true)
                .tabItem { AppTab.home.label }.tag(AppTab.home)
            DownloadedAppsView(embedded: true)
                .tabItem { AppTab.downloads.label }.tag(AppTab.downloads)
            account
                .tabItem { AppTab.account.label }.tag(AppTab.account)
            SettingsView(embedded: true)
                .tabItem { AppTab.settings.label }.tag(AppTab.settings)
        }
        .tint(Color.primary)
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
        .onChange(of: appData.isAuthenticated) { authenticated in
            if authenticated, appData.openVersionsAfterLogin {
                appData.openVersionsAfterLogin = false
                appData.openAppSelection(appData.appLink, country: appData.selectedCatalogCountry)
            }
        }
    }

    private var profile: some View {
        HStack(spacing: 14) {
            Image(systemName: "person.fill")
                .font(.system(size: 30)).foregroundStyle(.secondary)
                .frame(width: 60, height: 60)
                .background(AppPalette.selection, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Apple account").font(.title3.weight(.semibold))
                Text(appData.isAuthenticated ? appData.appleId : "Sign in to choose and download App Store versions.".localized)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }.padding(.vertical, 6)
    }

    private var account: some View {
        NavigationStack {
            List {
                Section { ScreenHeading(title: "Account", collapsed: $accountCollapsed) }
                if !appData.profiles.isEmpty {
                    Section("Accounts") {
                        ForEach(appData.profiles.keys.sorted(), id: \.self) { id in
                            Button(appData.profiles[id] ?? id) { appData.switchProfile(id) }
                                .swipeActions {
                                    Button("Sign out", role: .destructive) { appData.forgetProfile(id) }
                                }
                        }
                    }.disabled(!appData.canSwitch)
                }
                if appData.isAuthenticated {
                    Section {
                        profile
                        LabeledContent("Account region", value: appData.accountCountry.uppercased())
                        NavigationLink { PurchaseList() } label: { Label("Purchased", systemImage: "bag") }
                        Button { appData.switchProfile(nil) } label: { Label("Add account", systemImage: "person.badge.plus") }
                            .disabled(!appData.canSwitch)
                    }.listRowBackground(AppPalette.panel)
                    Section {
                        Button("Sign out", role: .destructive) { confirmLogout = true }
                            .disabled(appData.isAuthenticating || appData.isDowngrading || appData.storeRequestCount > 0 || appData.showStoreVersions)
                    }.listRowBackground(AppPalette.panel)
                } else {
                    Section { profile }.listRowBackground(AppPalette.panel)
                    loginSection
                    Section { NavigationButtons().listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
                }
                Section {
                    ForEach([AppTab.downloads, .settings], id: \.self) { tab in
                        Button { appData.selectedTab = tab } label: {
                            HStack {
                                tab.label
                                Spacer()
                                Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary)
                            }
                        }.buttonStyle(GlassRowStyle())
                    }
                }.listRowBackground(AppPalette.panel)
            }
            .glassCanvas()
            .navigationTitle(accountCollapsed ? "Account".localized : "")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Sign out of Apple account?", isPresented: $confirmLogout) {
                Button("Sign out", role: .destructive) {
                    appData.openVersionsAfterLogin = false
                    appData.logoutStoreAccount()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Downloaded IPAs will stay on this device.")
            }
        }
    }

    private var loginSection: some View {
        Group {
            Section {
                VStack {
                    TextField("Apple ID".localized, text: $appData.appleId)
                        .modifier(AccountFieldStyle())
                        .disabled(appData.hasSent2FACode || appData.isAuthenticating)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .textContentType(.username)

                    HStack {
                        if appData.showPassword {
                            TextField("Password".localized, text: $appData.password)
                                .textContentType(.password)
                                .modifier(AccountFieldStyle())
                                .disabled(appData.hasSent2FACode || appData.isAuthenticating)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        } else {
                            SecureField("Password".localized, text: $appData.password)
                                .textContentType(.password)
                                .modifier(AccountFieldStyle())
                                .disabled(appData.hasSent2FACode || appData.isAuthenticating)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        Button(action: {
                            appData.showPassword.toggle()
                        }) {
                            Image(systemName: appData.showPassword ? "eye" : "eye.slash")
                                .frame(width: 44, height: 44, alignment: .center)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel((appData.showPassword ? "Hide password" : "Show password").localized)
                    }
                }
                if appData.isAuthenticating {
                    HStack(spacing: 12) {
                        ProgressView()
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appData.applicationStatus.localized).font(.subheadline)
                        }
                        Spacer(minLength: 0)
                        Button("Cancel") { appData.cancelAppleLogin() }
                            .buttonStyle(.borderless)
                    }
                    .accessibilityElement(children: .contain)
                }
                if !appData.authenticationError.isEmpty {
                    Text(appData.authenticationError.localized).font(.subheadline).foregroundStyle(.red).textSelection(.enabled)
                }
            }
            if appData.hasSent2FACode {
                Section {
                    TextField("2FA Code".localized, text: $appData.code)
                        .modifier(AccountFieldStyle())
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .disabled(appData.isAuthenticating)
                    VStack(spacing: 10) {
                        Button { appData.requestNewVerificationCode() } label: {
                            Label((appData.isCodeResendCoolingDown ? "Wait before requesting another code" : "Request new code").localized, systemImage: "arrow.clockwise")
                                .frame(maxWidth: .infinity, minHeight: 28)
                        }
                        .glassControl(prominent: true)
                        .disabled(appData.isAuthenticating || appData.isCodeResendCoolingDown || !appData.signInForm.canRequestNewCode)
                        Button { appData.changeAppleAccount() } label: {
                            Label("Change Apple ID", systemImage: "person.crop.circle")
                                .frame(maxWidth: .infinity, minHeight: 28)
                        }
                        .glassControl()
                        .disabled(appData.isAuthenticating)
                    }
                } header: {
                    Label("Verification Code", systemImage: "key.viewfinder")
                } footer: {
                    Text("Apple decides when to send a code. You can also obtain one in your trusted device’s Apple account settings.")
                }
            }
        }
    }

}

#Preview {
    ContentView()
        .environmentObject(AppData.shared)
}

private struct AccountFieldStyle: ViewModifier {
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color(uiColor: .quaternarySystemFill), in: RoundedRectangle(cornerRadius: 16))
            .opacity(enabled ? 1 : 0.6)
    }
}

private extension AppTab {
    static var destinations: [AppTab] { [.home, .downloads, .search, .account, .settings] }

    @MainActor @ViewBuilder var label: some View {
        switch self {
        case .home: Label("Home", systemImage: "house.fill")
        case .downloads: Label("Library", systemImage: "arrow.down.circle.fill")
        case .search: Label("App Store", systemImage: "magnifyingglass")
        case .account: Label("Account", systemImage: "person.crop.circle.fill")
        case .settings: Label("Settings", systemImage: "gearshape.fill")
        }
    }
}

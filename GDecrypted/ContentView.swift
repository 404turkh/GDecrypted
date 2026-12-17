import SwiftUI
import PartyUI
import MapleSAP

struct ContentView: View {
    @EnvironmentObject var appData: AppData
    @StateObject private var device = DeviceWorkflow.shared
    @State private var confirmLogout = false

    @Environment(\.horizontalSizeClass) private var width

    private func destination(_ title: LocalizedStringKey, _ icon: String, _ tab: AppTab) -> some View {
        let selected = appData.selectedTab == tab
        return Button { appData.selectedTab = tab } label: {
            HStack(spacing: 12) {
                Image(icon).renderingMode(.template).resizable().scaledToFit()
                    .frame(width: 24, height: 24).accessibilityHidden(true)
                Text(title).font(.body.weight(selected ? .medium : .regular))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .foregroundStyle(selected ? AppPalette.accent : Color.primary)
            .background(selected ? AppPalette.selection : Color.clear, in: Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var navigation: some View {
        if width == .regular {
            NavigationSplitView {
                ScrollView {
                    VStack(spacing: 2) {
                        destination("Home", "GDHome", .home)
                        destination("Library", "GDLibrary", .downloads)
                        destination("App Store", "GDSearch", .search)
                        destination("Favourites", "GDStar", .favourites)
                        destination("Account", "GDAccount", .account)
                        destination("Settings", "GDSettings", .settings)
                    }
                    .padding(.horizontal, 14).padding(.top, 14)
                }
                .background(AppPalette.sidebar.ignoresSafeArea())
                .navigationTitle(Text(verbatim: "GDecrypted"))
                .navigationSplitViewColumnWidth(min: 225, ideal: 274, max: 320)
            } detail: {
                switch appData.selectedTab {
                case .home: AppSearchView(embedded: true, dashboard: true)
                case .search: AppSearchView(embedded: true)
                case .downloads: DownloadedAppsView(embedded: true)
                case .favourites: FavouritesView(embedded: true)
                case .account: account
                case .settings: SettingsView(embedded: true)
                }
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            compactTabs
        }
    }

    private var compactTabs: some View {
        TabView(selection: Binding<AppTab>(
            get: { appData.selectedTab == .search ? .home : appData.selectedTab },
            set: { appData.selectedTab = $0 }
        )) {
            AppSearchView(embedded: true, dashboard: true)
                .tabItem { Label("Home", image: "GDHome") }.tag(AppTab.home)
            DownloadedAppsView(embedded: true)
                .tabItem { Label("Library", image: "GDLibrary") }.tag(AppTab.downloads)
            FavouritesView(embedded: true)
                .tabItem { Label("Favourites", image: "GDStar") }.tag(AppTab.favourites)
            account
                .tabItem { Label("Account", image: "GDAccount") }.tag(AppTab.account)
            SettingsView(embedded: true)
                .tabItem { Label("Settings", image: "GDSettings") }.tag(AppTab.settings)
        }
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

    private var account: some View {
        NavigationStack {
            List {
                if appData.isAuthenticated {
                    Section("Signed in") {
                        Label(appData.appleId, image: "GDAccount")
                        LabeledContent("Account region", value: appData.accountCountry.uppercased())
                    }
                    Section {
                        Button("Sign out", role: .destructive) { confirmLogout = true }
                            .disabled(appData.isAuthenticating || appData.isDowngrading || appData.storeRequestCount > 0 || appData.showStoreVersions)
                    } footer: {
                        Text("Signing out keeps your favourites and downloaded IPAs.")
                    }
                } else {
                    LoginSection
                    Section { NavigationButtons().listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
                }
            }
            .glassCanvas()
            .navigationTitle("Apple account")
            .navigationBarTitleDisplayMode(.large)
            .alert("Sign out of Apple account?", isPresented: $confirmLogout) {
                Button("Sign out", role: .destructive) {
                    appData.openVersionsAfterLogin = false
                    appData.logoutStoreAccount()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your favourites and downloaded IPAs will stay on this device.")
            }
        }
    }

    private var LoginSection: some View {
        Group {
            Section(header: HeaderLabel(text: "Login".localized, icon: "icloud"), footer: Text("Sign in to choose and download App Store versions.")) {
                VStack {
                    TextField("Apple ID".localized, text: $appData.appleId)
                        .modifier(TextFieldBackground())
                        .disabled(appData.hasSent2FACode || appData.isAuthenticating)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .textContentType(.username)
                    
                    HStack {
                        if appData.showPassword {
                            TextField("Password".localized, text: $appData.password)
                                .textContentType(.password)
                                .modifier(TextFieldBackground())
                                .disabled(appData.hasSent2FACode || appData.isAuthenticating)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        } else {
                            SecureField("Password".localized, text: $appData.password)
                                .textContentType(.password)
                                .modifier(TextFieldBackground())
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
                        .modifier(TextFieldBackground())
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
                            Label("Change Apple ID", image: "GDAccount")
                                .frame(maxWidth: .infinity, minHeight: 28)
                        }
                        .glassControl()
                        .disabled(appData.isAuthenticating)
                    }
                } header: {
                    HeaderLabel(text: "Verification Code".localized, icon: "key.viewfinder")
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

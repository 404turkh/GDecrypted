import SwiftUI

struct DeviceAppsPage: View {
    @ObservedObject private var service = LocalInstallation.shared
    @State private var query = ""

    var body: some View {
        List {
            Section {
                if service.paired {
                    if service.busy { ProgressView() }
                    else if service.status != "Connected" && !service.status.isEmpty { Text(service.status.localized) }
                    else if service.apps.isEmpty { Text("No records") }
                } else {
                VStack(spacing: 12) {
                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .font(.system(size: 40)).foregroundStyle(.secondary)
                    Text("Pair for Native Install First").font(.headline)
                    Text("Pair your device in Installation settings to view installed apps.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                NavigationLink { InstallationOptions(tab: 1) } label: {
                    Label("Open Installation Settings", systemImage: "arrow.down.square")
                }
            }.listRowBackground(AppPalette.panel)
            if service.paired {
                ForEach(service.apps.filter { query.isEmpty || $0.id.localizedCaseInsensitiveContains(query) || $0.name?.localizedCaseInsensitiveContains(query) == true }) { app in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.name ?? app.id).font(.headline)
                        Text([app.version, app.id].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
            }
        }
        .task { await service.refresh() }
        .refreshable { await service.refresh() }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic))
        .glassCanvas().navigationTitle("Apps on this device").navigationBarTitleDisplayMode(.inline)
    }
}

struct InstallationOptions: View {
    @State var tab = 0
    @AppStorage("nativeInstall") private var native = false
    @AppStorage("customManifest") private var custom = false
    @AppStorage("manifestEndpoint") private var endpoint = ""

    var body: some View {
        List {
            Section {
                Picker("Installation settings", selection: $tab) {
                    Text("One-tap").tag(0)
                    Text("Native").tag(1)
                    Text("Certificate").tag(2)
                    Text("Proxy").tag(3)
                }.pickerStyle(.segmented)
            }
            switch tab {
            case 0:
                Section {
                    Label("The package stays on this device", systemImage: "iphone")
                    Button { native = false; custom = false } label: {
                        Label("Use default manifest service", systemImage: (!native && !custom) ? "checkmark.circle" : "circle")
                    }
                }
            case 1:
                PairingControls()
            case 2:
                NavigationLink { SigningSettingsView() } label: {
                    Label("Signing identity", systemImage: "checkmark.shield")
                }
            default:
                Section("Proxy service") {
                    TextField("Manifest service address", text: $endpoint)
                        .keyboardType(.URL).autocorrectionDisabled().textInputAutocapitalization(.never)
                    Toggle("Use custom service", isOn: $custom)
                        .onChange(of: custom) { if $0 { native = false } }
                        .disabled(!custom && URLComponents(string: endpoint)?.scheme != "https")
                }
            }
            DisclosureGroup("Installation help") {
                Text("Use a trusted HTTPS manifest service. It receives the app name, version, bundle ID and local download address.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }.glassCanvas().navigationTitle("Installation settings").navigationBarTitleDisplayMode(.inline)
    }
}

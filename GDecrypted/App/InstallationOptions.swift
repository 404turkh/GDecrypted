import SwiftUI

struct DeviceAppsPage: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .font(.system(size: 40)).foregroundStyle(.secondary)
                    Text("Pair for Native Install First").font(.headline)
                    Text("Pair your device in Installation settings to view installed apps.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 14)
                NavigationLink { InstallationOptions(tab: 1) } label: {
                    Label("Open Installation Settings", systemImage: "arrow.down.square")
                }
            }.listRowBackground(AppPalette.panel)
        }.glassCanvas().navigationTitle("Apps on this device").navigationBarTitleDisplayMode(.inline)
    }
}

struct InstallationOptions: View {
    @State var tab = 0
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
                    Toggle("Use default manifest service", isOn: Binding(get: { !custom }, set: { custom = !$0 }))
                }
            case 1:
                Section("Native") {
                    Label("Device pairing is unavailable in this build.", systemImage: "iphone.slash")
                }
            case 2:
                NavigationLink { SigningSettingsView() } label: {
                    Label("Signing identity", systemImage: "checkmark.shield")
                }
            default:
                Section("Proxy service") {
                    TextField("Manifest service address", text: $endpoint)
                        .keyboardType(.URL).autocorrectionDisabled().textInputAutocapitalization(.never)
                    Toggle("Use custom service", isOn: $custom)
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

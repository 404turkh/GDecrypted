import SwiftUI

struct SettingsView: View {
    var embedded = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @AppStorage("autoCleanApp") var autoCleanApp: Bool = true
    @ObservedObject private var localizationManager = LocalizationManager.shared

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 16) {
                        AppInfoCell()
                        let links = dynamicTypeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(spacing: 10))
                            : AnyLayout(HStackLayout(spacing: 10))
                        links {
                            Link(destination: URL(string: "https://github.com/404turkh")!) {
                                Label("5gokturk", systemImage: "person.crop.circle.fill")
                                    .frame(maxWidth: .infinity, minHeight: 32)
                            }
                            Link(destination: URL(string: "https://github.com/404turkh/GDecrypted")!) {
                                Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                                    .frame(maxWidth: .infinity, minHeight: 32)
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                        .glassControl()
                    }
                    .padding(.vertical, 6)
                }
                Section {
                    Picker(selection: $localizationManager.currentLanguage) {
                        ForEach(Language.allCases) { language in
                            Text(verbatim: language.displayName).tag(language)
                        }
                    } label: {
                        Label { Text("Language".localized) } icon: { SymbolTile(name: "globe", color: .indigo) }
                    }
                    .pickerStyle(.navigationLink)
                    Toggle(isOn: $autoCleanApp) {
                        Label { Text("Auto-Clean App".localized) } icon: { SymbolTile(name: "sparkles") }
                    }
                } footer: {
                    Text("Auto-Clean Description".localized)
                }
                Section {
                    NavigationLink {
                        DeviceSetupView()
                    } label: {
                        Label { Text("Decrypter") } icon: { SymbolTile(name: "lock.open.fill", color: .blue) }
                    }
                    #if DEBUG
                    NavigationLink {
                        GDecryptedDebugConsole()
                    } label: {
                        Label { Text("Debug console") } icon: { SymbolTile(name: "terminal.fill", color: .gray) }
                    }
                    #endif
                }
                Section {
                    Link(destination: URL(string: "https://github.com/404turkh/GDecrypted/issues")!) {
                        Label("Help translate GDecrypted", systemImage: "character.bubble")
                    }
                }
            }
            .glassCanvas()
            .navigationTitle("Settings".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !embedded {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                }
            }
        }
    }
}

#if DEBUG
private struct GDecryptedDebugConsole: View {
    @EnvironmentObject private var appData: AppData
    private var report: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return (["GDecrypted \(version) (\(build)) — Debug", "OS: \(ProcessInfo.processInfo.operatingSystemVersionString)"] + appData.debugEvents).joined(separator: "\n")
    }
    var body: some View {
        List {
            Section("Session diagnostics") {
                Text(report).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                ShareLink(item: report) { Label("Share diagnostics", systemImage: "square.and.arrow.up") }
                Button("Clear diagnostics", role: .destructive) { appData.debugEvents.removeAll() }
            }
            Section { Text("Only local, bounded event codes and stages are recorded. No passwords, verification codes, tokens, cookies or account identifiers are included.") }
        }
        .glassCanvas()
        .navigationTitle("Debug console")
    }
}
#endif

import SwiftUI

struct SettingsView: View {
    var embedded = false
    @Environment(\.dismiss) private var dismiss

    @AppStorage("displayMode") private var displayMode = "dark"
    @AppStorage("autoCleanApp") var autoCleanApp: Bool = true
    @ObservedObject private var localizationManager = LocalizationManager.shared

    private func projectLink(_ title: LocalizedStringKey, _ symbol: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            HStack {
                Label { Text(title).foregroundStyle(.primary) } icon: { SymbolTile(name: symbol) }
                Spacer()
                Image(systemName: "arrow.up.right").font(.footnote.weight(.medium)).foregroundStyle(.secondary)
            }.contentShape(Rectangle())
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Preferences") {
                    Picker(selection: $displayMode) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    } label: {
                        Label { Text("Appearance") } icon: { SymbolTile(name: "paintbrush") }
                    }
                    .pickerStyle(.navigationLink)
                    Picker(selection: $localizationManager.overrideLanguage) {
                        ForEach(Language.allCases) { language in
                            Text(verbatim: language.displayName).tag(Optional(language))
                        }
                        Text("System").tag(nil as Language?)
                    } label: {
                        Label { Text("Language".localized) } icon: { SymbolTile(name: "globe") }
                    }
                    .pickerStyle(.navigationLink)
                }.listRowBackground(AppPalette.panel)
                Section {
                    Toggle(isOn: $autoCleanApp) {
                        Label { Text("Auto-Clean App".localized) } icon: { SymbolTile(name: "sparkles") }
                    }
                } footer: {
                    Text("Auto-Clean Description".localized)
                }.listRowBackground(AppPalette.panel)
                Section {
                    NavigationLink {
                        DeviceSetupView()
                    } label: {
                        Label { Text("Decrypter") } icon: { SymbolTile(name: "lock.open") }
                    }
                    #if DEBUG
                    NavigationLink {
                        GDecryptedDebugConsole()
                    } label: {
                        Label { Text("Debug console") } icon: { SymbolTile(name: "chevron.left.forwardslash.chevron.right") }
                    }
                    #endif
                } header: {
                    Text("Tools").font(.headline).foregroundStyle(.secondary).textCase(nil)
                }.listRowBackground(AppPalette.panel)
                Section {
                    AppInfoCell()
                    projectLink("5gokturk", "person.crop.circle", "https://github.com/404turkh")
                    projectLink("GitHub", "chevron.left.forwardslash.chevron.right", "https://github.com/404turkh/GDecrypted")
                    Link(destination: URL(string: "https://www.instagram.com/5gokturk/")!) {
                        Label("Instagram", image: "GDInstagram")
                    }
                    projectLink("Help translate GDecrypted", "bubble.left.and.bubble.right", "https://github.com/404turkh/GDecrypted/issues")
                }.listRowBackground(AppPalette.panel)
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

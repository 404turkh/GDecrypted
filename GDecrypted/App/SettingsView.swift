import SwiftUI

struct SettingsView: View {
    @State private var languageSheet = false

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
        List {
            Section {
                NavigationLink {
                    Form {
                        Section {
                            Toggle("Auto-Clean App".localized, isOn: $autoCleanApp)
                        } footer: { Text("Auto-Clean Description".localized) }
                        NavigationLink { DeviceSetupView() } label: { Label("Decrypter", systemImage: "lock.open") }
                    }.glassCanvas().navigationTitle("Downloads")
                } label: { Label("Downloads", systemImage: "arrow.down.circle") }
                NavigationLink { WatchList() } label: { Label("Follow", systemImage: "bell") }
                Picker(selection: $displayMode) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                } label: {
                    Label { Text("Appearance") } icon: { SymbolTile(name: "paintbrush") }
                }
                .pickerStyle(.navigationLink)
                Button { languageSheet = true } label: {
                    HStack {
                        Label("Language", systemImage: "globe")
                        Spacer()
                        Text(localizationManager.currentLanguage.displayName).foregroundStyle(.secondary)
                        Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary)
                    }
                }
                ExtraPreferences()
                NavigationLink { InstallationOptions() } label: { Label("Installation settings", systemImage: "arrow.down.square") }
                NavigationLink { LibraryTools() } label: { Label("Storage & backup", systemImage: "externaldrive") }
                NavigationLink { StoreUpdates() } label: { Label("App updates", systemImage: "arrow.triangle.2.circlepath") }
                #if DEBUG
                NavigationLink {
                    GDecryptedDebugConsole()
                } label: {
                    Label { Text("Debug console") } icon: { SymbolTile(name: "chevron.left.forwardslash.chevron.right") }
                }
                #endif
            }.listRowBackground(AppPalette.panel)
            Section {
                AppInfoCell()
                ExtraPreferences(updates: true)
            }.listRowBackground(AppPalette.panel)
            Section {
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
        .sheet(isPresented: $languageSheet) {
            NavigationStack {
                List {
                    languageRow(nil)
                    ForEach(Language.allCases) { language in languageRow(language) }
                }
                .glassCanvas(sheet: true).navigationTitle("Language").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { languageSheet = false } }
                }
            }.tint(AppPalette.accent)
        }
    }

    private func languageRow(_ language: Language?) -> some View {
        Button {
            localizationManager.overrideLanguage = language
            languageSheet = false
        } label: {
            HStack {
                Text(verbatim: language?.displayName ?? "System".localized)
                Spacer()
                if localizationManager.overrideLanguage == language { Image(systemName: "checkmark") }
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

import SwiftUI
import LocalAuthentication
import Combine

struct ProtectedRoot: View {
    @EnvironmentObject private var data: AppData
    @Environment(\.scenePhase) private var phase
    @AppStorage("lockEnabled") private var enabled = false
    @AppStorage("releaseChecks") private var check = false
    @State private var open = !UserDefaults.standard.bool(forKey: "lockEnabled")
    @State private var context: LAContext?
    @State private var update = ""
    @State private var notified = false

    var body: some View {
        Group {
            if enabled && !open {
                Button { unlock() } label: {
                    Label("Unlock", systemImage: "lock.fill").font(.title3)
                }.disabled(context != nil)
            } else {
                ContentView().onOpenURL { url in
                    guard url.scheme == "gdecrypted", !["device-result", "device-cancelled"].contains(url.host ?? ""),
                          let link = String(url.absoluteString.dropFirst("gdecrypted:".count)).removingPercentEncoding else { return }
                    data.openAppSelection(link)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: phase) { state in
            if state == .background && enabled {
                open = false
                context?.invalidate()
                context = nil
            }
        }
        .task(id: check && phase == .active && (!enabled || open)) {
            guard check, phase == .active, !enabled || open else { return }
            let defaults = UserDefaults.standard
            guard Date().timeIntervalSince1970 - defaults.double(forKey: "lastReleaseCheck") > 86400 else { return }
            do {
                let version = try await Release.latest()
                try Task.checkCancellation()
                guard check else { return }
                defaults.set(Date().timeIntervalSince1970, forKey: "lastReleaseCheck")
                if Release.newer(version), defaults.string(forKey: "notifiedVersion") != version {
                    update = version
                    notified = true
                    defaults.set(version, forKey: "notifiedVersion")
                }
            } catch {}
        }
        .alert("Update available", isPresented: $notified) {
            Button("Download") { UIApplication.shared.open(Release.page) }
            Button("Close", role: .cancel) {}
        } message: { Text(verbatim: "GDecrypted " + update) }
    }

    private func unlock() {
        let request = LAContext()
        context = request
        Task {
            let valid = (try? await request.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock".localized)) == true
            guard context === request else { return }
            context = nil
            if valid && phase != .background { open = true }
        }
    }
}

private struct Release: Decodable {
    let tag_name: String
    static let page = URL(string: "https://github.com/404turkh/GDecrypted/releases/latest")!
    static func latest() async throws -> String {
        let url = URL(string: "https://api.github.com/repos/404turkh/GDecrypted/releases/latest")!
        let (bytes, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let tag = try JSONDecoder().decode(Self.self, from: bytes).tag_name
        return String(tag.drop(while: { $0 == "v" || $0 == "V" }))
    }
    static func newer(_ version: String) -> Bool {
        let installed = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return version.compare(installed, options: .numeric) == .orderedDescending
    }
}

struct ExtraPreferences: View {
    @AppStorage("lockEnabled") private var locked = false
    @AppStorage("releaseChecks") private var automatic = false
    @State private var icon = UIApplication.shared.alternateIconName ?? ""
    @State private var message = ""
    @State private var checking = false
    @State private var verifying = false

    var body: some View {
        Section {
            NavigationLink { LibraryTools() } label: { Label("Storage & backup", systemImage: "externaldrive") }
            NavigationLink { StoreUpdates() } label: { Label("App updates", systemImage: "arrow.triangle.2.circlepath") }
            Toggle(isOn: Binding(get: { locked }, set: verify)) {
                Label("App lock", systemImage: "faceid")
            }.disabled(verifying)
            if UIApplication.shared.supportsAlternateIcons {
                Picker(selection: Binding(get: { icon }, set: changeIcon)) {
                    Text("Default").tag("")
                    Text("Graphite").tag("Graphite")
                    Text("Ocean").tag("Ocean")
                } label: { Label("App icon", systemImage: "app") }
            }
        }
        Section {
            Toggle("Check automatically", isOn: $automatic)
            Button("Check for updates") {
                checking = true
                Task {
                    defer { checking = false }
                    do {
                        let version = try await Release.latest()
                        message = (Release.newer(version) ? "Update available" : "Up to date").localized + " · " + version
                    } catch { message = error.localizedDescription }
                }
            }.disabled(checking)
            if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
            Link("Releases", destination: Release.page)
        } header: { Text(verbatim: "GDecrypted") }
    }

    private func verify(_ value: Bool) {
        verifying = true
        Task {
            defer { verifying = false }
            do {
                if try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "App lock".localized) {
                    locked = value
                }
            } catch { AppNotice.present(title: "App lock".localized, body: error.localizedDescription) }
        }
    }

    private func changeIcon(_ name: String) {
        UIApplication.shared.setAlternateIconName(name.isEmpty ? nil : name) { error in
            Task { @MainActor in
                if let error { AppNotice.present(title: "App icon".localized, body: error.localizedDescription) }
                icon = UIApplication.shared.alternateIconName ?? ""
            }
        }
    }
}

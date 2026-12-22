import SwiftUI
import Combine
import UniformTypeIdentifiers

nonisolated struct DeviceApplication: Decodable, Identifiable, Sendable {
    let bundle_id: String
    let name: String?
    let version: String?
    var id: String { bundle_id }
}

@MainActor
final class LocalInstallation: ObservableObject {
    static let shared = LocalInstallation()
    private static let key = "remote-pairing"
    @Published private(set) var paired = (try? DeviceKeychain.read(LocalInstallation.key)) != nil
    @Published private(set) var busy = false
    @Published private(set) var apps: [DeviceApplication] = []
    @Published var status = ""

    func importFile(_ url: URL) throws {
        guard !busy else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let bytes = try file.read(upToCount: 65537), bytes.count <= 65536,
              let record = try PropertyListSerialization.propertyList(from: bytes, format: nil) as? [String: Any],
              (record["public_key"] as? Data)?.count == 32, (record["private_key"] as? Data)?.count == 32,
              let id = record["identifier"] as? String, !id.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        try DeviceKeychain.write(bytes, account: Self.key)
        paired = true
        apps = []
        status = ""
    }

    func remove() throws {
        guard !busy else { return }
        try DeviceKeychain.remove(Self.key)
        paired = false
        apps = []
        status = ""
        UserDefaults.standard.set(false, forKey: "nativeInstall")
    }

    func run(package: URL? = nil, bundle: String = "*") async throws {
        guard !busy else { throw URLError(.resourceUnavailable) }
        guard let bytes = try DeviceKeychain.read(Self.key) else { throw CocoaError(.fileNoSuchFile) }
        let port = UserDefaults.standard.string(forKey: "pairPort") ?? "49152"
        guard let number = UInt16(port), number > 0 else { throw URLError(.badURL) }
        busy = true
        status = ""
        defer { busy = false }
        let result = try await Task.detached(priority: .userInitiated) {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try bytes.write(to: url, options: [.atomic, .completeFileProtection])
            defer { try? FileManager.default.removeItem(at: url) }
            var request: [String: Any] = ["pairing_file": url.path, "host": "10.7.0.1",
                                          "port": Int(number), "bundle_id": bundle]
            if let package { request["ipa"] = package.path }
            let json = try JSONSerialization.data(withJSONObject: request)
            let pointer = String(decoding: json, as: UTF8.self).withCString { input in
                package == nil ? GDLocalList(input) : GDLocalInstall(input, nil, nil)
            }
            guard let pointer else { throw URLError(.badServerResponse) }
            defer { GDLocalFree(pointer) }
            let reply = Data(bytes: pointer, count: strlen(pointer))
            return try JSONDecoder().decode(LocalReply.self, from: reply)
        }.value
        guard result.ok else { throw URLError(.cannotConnectToHost) }
        if package == nil {
            guard let inventory = result.apps else { throw URLError(.cannotParseResponse) }
            apps = inventory.sorted { ($0.name ?? $0.id).localizedStandardCompare($1.name ?? $1.id) == .orderedAscending }
        }
        status = package == nil ? "Connected" : "Installation finished"
    }

    func refresh() async {
        guard paired && !busy else { return }
        do { try await run() }
        catch { apps = []; status = error.localizedDescription }
    }
}

private nonisolated struct LocalReply: Decodable, Sendable {
    let ok: Bool
    let apps: [DeviceApplication]?
}

struct PairingControls: View {
    @ObservedObject private var service = LocalInstallation.shared
    @AppStorage("pairPort") private var port = "49152"
    @AppStorage("nativeInstall") private var enabled = false
    @AppStorage("customManifest") private var custom = false
    @State private var importing = false

    var body: some View {
        Section {
            Toggle("Native", isOn: $enabled).disabled(!service.paired)
                .onChange(of: enabled) { if $0 { custom = false } }
            LabeledContent("Pairing", value: (service.paired ? "Imported" : "Not imported").localized)
            HStack {
                Text("Port")
                TextField("Port", text: $port).multilineTextAlignment(.trailing).keyboardType(.numberPad)
            }
            Button { importing = true } label: { Label("Import pairing file", systemImage: "square.and.arrow.down") }
            Button { Task { await service.refresh() } } label: {
                Label("Check connection", systemImage: "network")
            }.disabled(!service.paired)
            if service.paired {
                Button("Remove pairing", role: .destructive) {
                    do { try service.remove() } catch { service.status = error.localizedDescription }
                }
            }
            if service.busy { ProgressView() }
            if !service.status.isEmpty { Text(service.status.localized).foregroundStyle(.secondary) }
        } footer: {
            Text("Connect the local VPN and import this device’s remote pairing file.")
        }
        .disabled(service.busy)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            do { try service.importFile(result.get()) }
            catch { service.status = error.localizedDescription }
        }
    }
}

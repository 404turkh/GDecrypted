import SwiftUI
import Telegraph
import Darwin

struct TransferPage: View {
    var record: DownloadRecord? = nil
    @EnvironmentObject private var data: AppData
    @State private var invalidRequests = 0
    @State private var count = 0
    @State private var networkIP = ""
    @State private var deadline = Date()
    @Environment(\.scenePhase) private var phase
    @State private var server: Server?
    @State private var address = ""
    @State private var error = ""

    var body: some View {
        List {
            Section {
                if let record { Text(record.appName) }
                if server == nil {
                    if !error.isEmpty { Text(error).foregroundStyle(.secondary) }
                    Button("Start transfer") { start() }
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Sharing", systemImage: "dot.radiowaves.left.and.right")
                            .font(.subheadline.bold()).foregroundStyle(.green)
                        Text(verbatim: address).textSelection(.enabled).font(.body.monospaced())
                        HStack {
                            Button { UIPasteboard.general.string = address } label: {
                                Label("Copy address", systemImage: "doc.on.doc")
                            }
                            ShareLink(item: address) { Label("Share", systemImage: "square.and.arrow.up") }
                        }.buttonStyle(.bordered).buttonBorderShape(.capsule)
                    }.padding(.vertical, 10)
                    Button("Stop sharing", role: .destructive) { stop() }
                }
            } footer: {
                if server != nil {
                    Text("Open this address in a browser on the same Wi-Fi network. Shareable packages".localized + " (\(count)).")
                }
            }
            Section {
                Label("Sharing stops when you leave this page or after 10 idle minutes. iOS may pause it in the background.", systemImage: "clock")
                Label("Each session uses a new random link. Eight invalid requests stop sharing.", systemImage: "key")
                Label("Only eligible completed packages are available. Uploads and changes are disabled.", systemImage: "lock")
                Label("HTTP is unencrypted. Use only trusted Wi-Fi networks.", systemImage: "exclamationmark.shield")
            } header: { Text("Security").textCase(nil) }
            .font(.footnote).foregroundStyle(.secondary)
        }
        .glassCanvas().navigationTitle("Wi-Fi transfer").navigationBarTitleDisplayMode(.inline)
        .onAppear { if server == nil { start() } }
        .onDisappear { stop() }
        .onChange(of: data.completedDownloads.map(\.id)) { _ in
            // A new set of files requires a fresh sharing link.
            if server != nil && record == nil { stop(); start() }
        }
        .onChange(of: phase) { state in
            if state == .active { checkSession() }
        }
        .task(id: address) {
            guard !address.isEmpty else { return }
            while !Task.isCancelled && server != nil {
                let wait = max(0, min(5, deadline.timeIntervalSinceNow))
                do { try await Task.sleep(for: .seconds(wait)) } catch { return }
                guard !Task.isCancelled else { return }
                checkSession()
            }
        }
    }

    private func checkSession() {
        guard let server else { return }
        if Date() >= deadline {
            stop()
            error = "Sharing stopped after 10 idle minutes.".localized
        } else if !server.isRunning || wifiAddress() != networkIP {
            stop()
            error = "Wi-Fi connection changed. Start sharing again.".localized
        }
    }

    private func stop() {
        server?.stop(immediately: true)
        server = nil
        address = ""
    }

    private func start() {
        error = ""
        let entries = (record.map { [$0] } ?? data.completedDownloads).compactMap { item -> URL? in
            guard let url = item.exportableFileURL,
                  let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
                  values.isRegularFile == true, values.isSymbolicLink != true else { return nil }
            return url
        }
        if record != nil && entries.isEmpty { error = "Package unavailable for sharing".localized; return }
        guard let ip = wifiAddress() else {
            error = "Wi-Fi unavailable".localized
            return
        }
        let root = "/" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let path = record == nil ? root + "/" : root + "/0.ipa"
        let host = Server()
        host.concurrency = 1
        var links = [String]()
        for (index, file) in entries.enumerated() {
            let name = file.lastPathComponent.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            links.append("<p><a href=\"\(root)/\(index).ipa\">\(name)</a></p>")
            let identity = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.systemFileNumber] as? UInt64
            host.route(.GET, root + "/\(index).ipa") { _ in
                let current = try FileManager.default.attributesOfItem(atPath: file.path)
                guard let identity, identity == (current[.systemFileNumber] as? UInt64),
                      (current[.type] as? FileAttributeType) == .typeRegular else { return HTTPResponse(.notFound) }
                let bytes = try Data(contentsOf: file, options: .alwaysMapped)
                Task { @MainActor in
                    if address.hasSuffix(path), Date() < deadline { deadline = Date().addingTimeInterval(600) }
                }
                return HTTPResponse(.ok, headers: ["Content-Type": "application/octet-stream", "Cache-Control": "no-store",
                    "Content-Disposition": "attachment; filename=download-\(index).ipa"], body: bytes)
            }
        }
        if record == nil {
            let title = "Shareable packages".localized
            let page = Data(("<meta charset=utf-8><meta name=referrer content=no-referrer><h2>GDecrypted · \(title) (\(entries.count))</h2>" + links.joined()).utf8)
            host.route(.GET, regex: "^" + root + "/?$") { _ in
                Task { @MainActor in
                    if address.hasSuffix(path), Date() < deadline { deadline = Date().addingTimeInterval(600) }
                }
                return HTTPResponse(.ok, headers: ["Content-Type": "text/html", "Cache-Control": "no-store",
                    "Content-Security-Policy": "default-src 'none'"], body: page)
            }
        }
        host.route(.GET, regex: ".*") { _ in
            Task { @MainActor in
                guard address.hasSuffix(path) else { return }
                invalidRequests += 1
                if invalidRequests >= 8 {
                    stop()
                    error = "Sharing stopped after eight invalid requests.".localized
                }
            }
            return HTTPResponse(.notFound)
        }
        do {
            invalidRequests = 0
            try host.start(port: 0, interface: ip)
            let port = host.port
            guard host.isRunning, port != 0 else {
                host.stop(immediately: true)
                throw URLError(.cannotConnectToHost)
            }
            deadline = Date().addingTimeInterval(600)
            networkIP = ip
            count = entries.count
            server = host
            address = "http://\(ip):\(port)\(path)"
        } catch { self.error = error.localizedDescription }
    }

    private func wifiAddress() -> String? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let head else { return nil }
        defer { freeifaddrs(head) }
        var current: UnsafeMutablePointer<ifaddrs>? = head
        while let node = current {
            current = node.pointee.ifa_next
            guard String(cString: node.pointee.ifa_name) == "en0", let address = node.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }
            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(address, socklen_t(address.pointee.sa_len), &buffer, socklen_t(NI_MAXHOST), nil, 0, NI_NUMERICHOST) == 0 {
                return String(cString: buffer)
            }
        }
        return nil
    }
}

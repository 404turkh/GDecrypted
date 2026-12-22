import SwiftUI
import Telegraph
import Darwin

struct TransferPage: View {
    var record: DownloadRecord? = nil
    @EnvironmentObject private var data: AppData
    @State private var invalidRequests = 0
    @State private var activity = Date()
    private var files: [DownloadRecord] {
        (record.map { [$0] } ?? data.completedDownloads).filter { $0.exportableFileURL != nil }
    }
    @Environment(\.scenePhase) private var phase
    @State private var server: Server?
    @State private var address = ""
    @State private var error = ""

    var body: some View {
        List {
            Section {
                if let record { Text(record.appName) }
                if server == nil {
                    if files.isEmpty { Text("No records").foregroundStyle(.secondary) }
                    else { Button("Start transfer") { start() } }
                } else {
                    Label("Sharing", systemImage: "dot.radiowaves.left.and.right").foregroundStyle(.green)
                    Text(verbatim: address).textSelection(.enabled).font(.callout.monospaced())
                    HStack {
                        Button { UIPasteboard.general.string = address } label: { Label("Copy address", systemImage: "doc.on.doc") }
                        ShareLink(item: address) { Label("Share", systemImage: "square.and.arrow.up") }
                    }.buttonStyle(.bordered)
                    Button("Stop sharing", role: .destructive) { stop() }
                }
                if !error.isEmpty { Text(error) }
            } footer: {
                Text("Open the link on trusted Wi-Fi. HTTP is unencrypted. Sharing stops after 10 idle minutes or when you leave.")
            }
        }
        .glassCanvas().navigationTitle("Wi-Fi transfer")
        .onDisappear { stop() }
        .onChange(of: phase) { if $0 == .background { stop() } }
        .task(id: activity) {
            guard !address.isEmpty else { return }
            try? await Task.sleep(for: .seconds(600))
            if !Task.isCancelled { stop() }
        }
    }

    private func stop() {
        server?.stop(immediately: true)
        server = nil
        address = ""
    }

    private func start() {
        error = ""
        let entries = files.compactMap { $0.exportableFileURL }
        guard let ip = wifiAddress(), !entries.isEmpty else {
            error = "Wi-Fi unavailable".localized
            return
        }
        let port = Int.random(in: 49152...65535)
        let root = "/" + UUID().uuidString
        let path = record == nil ? root + "/index.html" : root + "/0.ipa"
        let host = Server()
        host.concurrency = 1
        var links = [String]()
        for (index, file) in entries.enumerated() {
            let name = file.lastPathComponent.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            links.append("<p><a href=\"\(index).ipa\">\(name)</a></p>")
            host.route(.GET, root + "/\(index).ipa") { _ in
                let bytes = try Data(contentsOf: file, options: .alwaysMapped)
                Task { @MainActor in activity = Date() }
                return HTTPResponse(.ok, headers: ["Content-Type": "application/octet-stream", "Cache-Control": "no-store",
                    "Content-Disposition": "attachment; filename=download-\(index).ipa"], body: bytes)
            }
        }
        if record == nil {
            let page = Data(("<meta charset=utf-8>" + links.joined()).utf8)
            host.route(.GET, path) { _ in
                Task { @MainActor in activity = Date() }
                return HTTPResponse(.ok, headers: ["Content-Type": "text/html", "Cache-Control": "no-store",
                    "Content-Security-Policy": "default-src 'none'"], body: page)
            }
        }
        host.route(.GET, regex: ".*") { _ in
            Task { @MainActor in
                guard address.hasSuffix(path) else { return }
                invalidRequests += 1
                if invalidRequests >= 8 { stop() }
            }
            return HTTPResponse(.notFound)
        }
        do {
            invalidRequests = 0
            try host.start(port: port, interface: ip)
            activity = Date()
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

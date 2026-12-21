import SwiftUI
import Telegraph
import Darwin

struct TransferPage: View {
    let record: DownloadRecord
    @Environment(\.scenePhase) private var phase
    @State private var server: Server?
    @State private var address = ""
    @State private var error = ""

    var body: some View {
        List {
            Section {
                Text(record.appName)
                if server == nil {
                    Button("Start transfer") { start() }
                } else {
                    Text(verbatim: address).textSelection(.enabled).font(.callout.monospaced())
                    Button("Stop", role: .destructive) { stop() }
                }
                if !error.isEmpty { Text(error) }
            } footer: {
                Text("Open the link on trusted Wi-Fi. HTTP is unencrypted. The link expires after 5 minutes or when you leave.")
            }
        }
        .glassCanvas().navigationTitle("Wi-Fi transfer")
        .onDisappear { stop() }
        .onChange(of: phase) { if $0 != .active { stop() } }
        .task(id: address) {
            guard !address.isEmpty else { return }
            try? await Task.sleep(for: .seconds(300))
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
        guard let ip = wifiAddress(), let file = record.exportableFileURL else {
            error = "Wi-Fi unavailable".localized
            return
        }
        let port = Int.random(in: 49152...65535)
        let path = "/" + UUID().uuidString + "/download.ipa"
        let host = Server()
        host.concurrency = 1
        host.route(.GET, path) { _ in
            let bytes = try Data(contentsOf: file, options: .alwaysMapped)
            return HTTPResponse(.ok, headers: ["Content-Type": "application/octet-stream", "Cache-Control": "no-store",
                "Content-Disposition": "attachment; filename=download.ipa"], body: bytes)
        }
        do {
            try host.start(port: port, interface: ip)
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

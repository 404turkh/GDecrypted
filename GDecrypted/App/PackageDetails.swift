import SwiftUI
import ZIPFoundation

nonisolated struct PackageFacts: Sendable {
    let minimum: String
    let permissions: [String]
    let architectures: String
    let bytes: Int64

    static func read(_ file: URL) throws -> Self {
        let archive = try Archive(url: file, accessMode: .read)
        guard let entry = archive.first(where: {
            $0.path.hasPrefix("Payload/") && $0.path.hasSuffix(".app/Info.plist") && $0.path.split(separator: "/").count == 3
        }), entry.uncompressedSize < 4_194_304 else { throw CocoaError(.fileReadCorruptFile) }
        var data = Data()
        _ = try archive.extract(entry) { block in
            guard data.count + block.count <= 4_194_304 else { throw CocoaError(.fileReadCorruptFile) }
            data.append(block)
        }
        guard let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        var cpus: [String] = []
        if let name = info["CFBundleExecutable"] as? String, !name.contains("/"),
           let binary = archive[String(entry.path.dropLast(10)) + name] {
            var header = Data()
            enum Stop: Error { case done }
            do {
                _ = try archive.extract(binary, skipCRC32: true) { block in
                    header.append(contentsOf: block.prefix(4096 - header.count))
                    if header.count >= 4096 { throw Stop.done }
                }
            } catch Stop.done {}
            func word(_ offset: Int) -> UInt32 {
                header[offset..<(offset + 4)].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
            }
            if header.count >= 8 {
                let magic = word(0)
                var values: [UInt32] = []
                if magic == 0xcafebabe || magic == 0xcafebabf {
                    let stride = magic == 0xcafebabe ? 20 : 32
                    for i in 0..<min(Int(word(4)), (header.count - 8) / stride) {
                        values.append(word(8 + i * stride))
                    }
                } else if magic == 0xcffaedfe || magic == 0xcefaedfe {
                    values = [word(4).byteSwapped]
                }
                let names: [UInt32: String] = [12: "ARM", 0x0100000c: "arm64", 7: "i386", 0x01000007: "x86_64"]
                cpus = values.map { names[$0] ?? String($0) }
            }
        }
        return Self(minimum: info["MinimumOSVersion"] as? String ?? "—",
                    permissions: info.keys.filter { $0.hasPrefix("NS") && $0.contains("UsageDescription") }.sorted(),
                    architectures: cpus.isEmpty ? "—" : cpus.joined(separator: ", "),
                    bytes: Int64(try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0))
    }
}

struct PackageDetails: View {
    let record: DownloadRecord
    @EnvironmentObject private var data: AppData
    @State private var otherID = ""
    @State private var first: PackageFacts?
    @State private var second: PackageFacts?
    @State private var error = ""

    private var others: [DownloadRecord] {
        data.completedDownloads.filter { $0.bundleID == record.bundleID && $0.id != record.id }
    }

    var body: some View {
        List {
            if !others.isEmpty {
                Picker("Compare versions", selection: $otherID) {
                    Text("—").tag("")
                    ForEach(others) { item in
                        Text(item.version + " · " + (item.build ?? item.externalVersionID) + " · " + item.date.formatted()).tag(item.id)
                    }
                }
            }
            if let first { facts(first, record) }
            if let second, let other = others.first(where: { $0.id == otherID }) { facts(second, other) }
            if !error.isEmpty { Text(error) }
            else if first == nil || (!otherID.isEmpty && second == nil) { ProgressView() }
        }
        .navigationTitle("IPA inspector").glassCanvas()
        .task(id: otherID) {
            error = ""
            second = nil
            do {
                if first == nil { first = try await inspect(record) }
                if let other = others.first(where: { $0.id == otherID }) { second = try await inspect(other) }
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }

    private func inspect(_ item: DownloadRecord) async throws -> PackageFacts {
        guard let file = item.fileURL else { throw CocoaError(.fileNoSuchFile) }
        let result = try await Task.detached { try PackageFacts.read(file) }.value
        try Task.checkCancellation()
        return result
    }

    private func facts(_ value: PackageFacts, _ item: DownloadRecord) -> some View {
        Section(item.version + " · " + (item.build ?? item.externalVersionID)) {
            LabeledContent("Bundle ID", value: item.bundleID)
            LabeledContent("Size", value: ByteCountFormatter.string(fromByteCount: value.bytes, countStyle: .file))
            LabeledContent("Minimum iOS", value: value.minimum)
            LabeledContent("CPU", value: value.architectures)
            LabeledContent("Privacy declarations", value: value.permissions.isEmpty ? "—" : value.permissions.joined(separator: "\n"))
        }
    }
}

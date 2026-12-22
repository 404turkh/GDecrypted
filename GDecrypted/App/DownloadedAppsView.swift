import SwiftUI
import UIKit

struct DownloadedAppsView: View {
    var embedded = false
    @EnvironmentObject var appData: AppData
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var device = DeviceWorkflow.shared
    @State private var deletion: DownloadRecord?
    @State private var infoRecord: DownloadRecord?
    @State private var exportRecord: DownloadRecord?
    @State private var signingDetails: DownloadRecord?
    @State private var confirmDeleteAll = false
    @State private var batch: [DownloadRecord] = []
    @State private var confirmDeletion = false
    @State private var deletionError = ""
    private enum Shelf: Hashable { case normal, decrypted }
    @State private var shelf: Shelf = .decrypted
    @State private var query = ""

    private var matches: [DownloadRecord] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return appData.completedDownloads.filter { record in
            guard record.isDecrypted == (shelf == .decrypted) else { return false }
            let fields = [record.appName, record.bundleID, record.version]
            return term.isEmpty || fields.contains { $0.localizedCaseInsensitiveContains(term) }
        }.sorted { $0.date > $1.date }
    }

    var body: some View {
        let records = matches
        return library(records)
    }

    private func library(_ records: [DownloadRecord]) -> some View {
        NavigationStack {
            List {
                if !appData.queue.isEmpty {
                    Section("Download queue") {
                        ForEach(appData.queue) { item in Text(item.trackName) }
                            .onDelete { appData.queue.remove(atOffsets: $0) }
                        if !appData.isDowngrading { Button("Resume") { appData.advanceQueue() } }
                        Button("Clear queue", role: .destructive) { appData.queue.removeAll() }
                    }
                }
                if appData.isDowngrading {
                    Section {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "arrow.down.circle.fill").font(.title2).foregroundStyle(.primary)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(appData.activeDownloadName.isEmpty ? "Downloading app".localized : appData.activeDownloadName)
                                        .font(.headline)
                                    Text(appData.downloadPhaseLabel.localized).font(.subheadline).foregroundStyle(AppPalette.muted)
                                }
                                Spacer(minLength: 0)
                                if let transfer = appData.transfer {
                                    Button {
                                        appData.paused.toggle()
                                        transfer.setPaused(appData.paused)
                                    } label: {
                                        Image(systemName: appData.paused ? "play.circle.fill" : "pause.circle.fill")
                                            .font(.title2).frame(width: 44, height: 44)
                                    }.buttonStyle(.borderless).accessibilityLabel(appData.paused ? "Resume" : "Pause")
                                }
                                Button { appData.storeTask?.cancel() } label: {
                                    Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary)
                                        .frame(minWidth: 44, minHeight: 44)
                                }
                                .buttonStyle(.borderless).accessibilityLabel("Cancel download")
                            }
                            if appData.showsDowngradeProgress {
                                ProgressView(value: appData.downgradeProgress)
                                HStack {
                                    Text(appData.downloadProgressText.localized)
                                    Spacer()
                                    Text("\(Int(appData.downgradeProgress * 100))%")
                                        .monospacedDigit()
                                }
                                .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }

                if device.activeRecord != nil {
                    Section {
                        HStack(spacing:12) {
                            ProgressView()
                            VStack(alignment:.leading,spacing:4) {
                                Text(device.activeRecord?.appName ?? "Decrypter".localized).font(.headline)
                                Text(device.activityTitle.localized).font(.subheadline).foregroundStyle(AppPalette.muted)
                            }
                            Spacer()
                            Button("Stop", role: .destructive) { device.stopDecryption() }
                                .buttonStyle(.borderless)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        if let progress = device.progress { ProgressView(value:progress) }
                    }
                }
                VStack(spacing: 20) {
                    Picker("Downloads", selection: $shelf) {
                        Text("Decrypted IPA").tag(Shelf.decrypted)
                        Text("Normal IPA").tag(Shelf.normal)
                    }
                    .pickerStyle(.segmented)
                    HStack {
                        Text((shelf == .decrypted ? "Decrypted IPA" : "Normal IPA").localized)
                            .font(.title3.bold())
                        Spacer()
                        Text(verbatim: String(records.count))
                            .font(.caption.weight(.medium)).monospacedDigit()
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(AppPalette.counter, in: Capsule())
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 6, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                if records.isEmpty {
                    emptyShelf.listRowBackground(Color.clear).listRowSeparator(.hidden)
                } else {
                    ForEach(records) { record in
                        Section { downloadRow(record) }
                    }
                }
            }
            .navigationTitle("Downloads")
            .searchable(text: $query, prompt: "Search library")
            .onChange(of: device.busy) { busy in
                if !busy { appData.restoreDownloadedIPA() }
            }
            .onChange(of: shelf) { _ in
                UISelectionFeedbackGenerator().selectionChanged()
            }
            .onChange(of: appData.isDowngrading) { running in
                if running { query = "" }
            }
            .navigationBarTitleDisplayMode(.inline)
            .glassCanvas()
            .toolbar {
                if embedded {
                    ToolbarItem(placement: .primaryAction) {
                        Button { appData.selectedTab = .search } label: {
                            Image(systemName: "plus")
                        }.accessibilityLabel("Search App Store")
                    }
                }
                if !records.isEmpty && query.isEmpty {
                    ToolbarItem(placement: .automatic) {
                        Menu {
                            Button("Delete this list", role: .destructive) { batch = records; confirmDeleteAll = true }
                                .disabled(appData.isDowngrading || device.busy)
                        } label: { Image(systemName: "ellipsis.circle") }
                        .accessibilityLabel("Library actions")
                    }
                }
                if !embedded { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            }

            .appSheet(item: $infoRecord) { record in
                LibraryInfoSheet(record: record)
            }
            .appSheet(item: $exportRecord) { record in
                if let url = record.exportableFileURL {
                    LibraryExportSheet(url: url)
                } else {
                    Text("Could not finish")
                }
            }
            .appSheet(item:$signingDetails) { record in
                NavigationStack {
                    if let summary = record.lastSigning { SigningDetailsView(summary:summary).toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { signingDetails = nil } } } }
                }
            }
            .alert("Delete downloaded IPA?", isPresented: $confirmDeletion) {
                if let record = deletion {
                    Button("Delete IPA", role: .destructive) {
                        do {
                            try withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                                try appData.deleteDownload(record)
                            }
                        }
                        catch {
                            appData.restoreDownloadedIPA()
                            deletionError = String(format: "Could not delete the download (code %lld).".localized, Int64((error as NSError).code))
                        }
                        deletion = nil
                    }
                }
                Button("Cancel", role: .cancel) { deletion = nil }
            } message: {
                Text("The saved IPA will be removed. The installed app and its data will stay on this device.")
            }
            .alert("Delete this list?", isPresented: $confirmDeleteAll) {
                Button("Delete all", role: .destructive) {
                    defer { batch = []; appData.restoreDownloadedIPA() }
                    do {
                        for item in batch where appData.completedDownloads.contains(where: {
                            $0.id == item.id && $0.date == item.date && $0.isDecrypted == item.isDecrypted
                        }) {
                            try appData.deleteDownload(item)
                        }
                    } catch {
                        deletionError = String(format: "Could not delete all downloads (code %lld).".localized, Int64((error as NSError).code))
                    }
                }
                Button("Cancel", role: .cancel) { batch = [] }
            } message: {
                Text(verbatim: (shelf == .decrypted ? "Decrypted IPA" : "Normal IPA").localized + " · " + String(batch.count))
            }
            .alert("Could not delete download", isPresented: Binding(
                get: { !deletionError.isEmpty }, set: { if !$0 { deletionError = "" } })) {
                    Button("OK") { deletionError = "" }
                } message: { Text(deletionError) }
            .onAppear { appData.restoreDownloadedIPA() }
        }
    }

    private var emptyShelf: some View {
        let unlocked = shelf == .decrypted
        return LibraryPlaceholder(
            icon: !query.isEmpty ? "magnifyingglass" : (unlocked ? "lock.open" : "lock"),
            title: (!query.isEmpty ? "No apps found" : (unlocked ? "No decrypted apps" : "No encrypted apps")).localized,
            detail: (!query.isEmpty ? "Try another search." : "Downloaded apps appear here.").localized
        )
    }

    private func downloadRow(_ record: DownloadRecord) -> some View {
        LibraryActionRow(record: record, info: { infoRecord = record },
                         export: { exportRecord = record },
                         signing: { signingDetails = record },
                         delete: { requestDeletion(record) })
    }

    private func requestDeletion(_ record: DownloadRecord) {
        deletion = record; confirmDeletion = true
    }
}

struct LibraryArtwork: View {
    let record: DownloadRecord
    var body: some View {
        AsyncImage(url: ArtworkIndex.url(for: record.bundleID)) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            Image(systemName: record.isDecrypted ? "lock.open.fill" : "shippingbox.fill").font(.title2).foregroundStyle(.secondary)
                .frame(width: 64, height: 64).background(AppPalette.panel)
        }
        .frame(width: 64, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct LibraryActionRow: View {
    let record: DownloadRecord
    let info: () -> Void
    let export: () -> Void
    let signing: () -> Void
    let delete: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var device = DeviceWorkflow.shared
    @State private var showingActions = false

    var body: some View {
        Button { showingActions = true } label: {
            HStack(spacing: 14) {
                LibraryArtwork(record: record)
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.appName).font(.headline).foregroundStyle(.primary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    Text(verbatim: record.version + " · " + record.bundleID)
                        .font(.subheadline).foregroundStyle(AppPalette.muted)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(GlassRowStyle())
        .accessibilityLabel("Options for \(record.appName)")
        .confirmationDialog(Text(verbatim: record.appName), isPresented: $showingActions,
                            titleVisibility: .visible) {
            Button("Install") { device.install(record) }.disabled(device.busy)
            if record.isDecrypted {
                Button("Signing options") { device.install(record, review: true) }.disabled(device.busy)
            }
            if record.exportableFileURL != nil {
                Button("Export", action: export)
            }
            if !record.isDecrypted {
                Button("Decrypt") { device.decrypt(record) }.disabled(device.busy)
                Button("Decrypt and install") { device.decrypt(record, install: true) }.disabled(device.busy)
            }
            if record.lastSigning != nil {
                Button("Signing details", action: signing)
            }
            Button("App Info", action: info)
            Button("Delete", role: .destructive, action: delete).disabled(device.busy)
            Button("Cancel", role: .cancel) {}
        }
    }
}

private struct LibraryInfoSheet: View {
    let record: DownloadRecord
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        LibraryArtwork(record: record)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(record.appName).font(.headline)
                            Text((record.isDecrypted ? "Decrypted IPA" : "Normal IPA").localized)
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    LabeledContent("Version", value: record.version)
                    if let build = record.build, !build.isEmpty { Text("Build: \(build)") }
                    LabeledContent("Bundle ID", value: record.bundleID).textSelection(.enabled)
                    LabeledContent("Version ID", value: record.externalVersionID).textSelection(.enabled)
                    LabeledContent("Download") { Text(record.date, style: .date) }
                    NavigationLink("IPA inspector") { PackageDetails(record: record) }
                    if record.exportableFileURL != nil {
                        NavigationLink("Wi-Fi transfer") { TransferPage(record: record) }
                    }
                }
            }
            .glassCanvas()
            .navigationTitle("App Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct LibraryExportSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

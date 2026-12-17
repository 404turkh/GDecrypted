import SwiftUI
import PartyUI

struct DownloadedAppsView: View {
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    var embedded = false
    @EnvironmentObject var appData: AppData
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var device = DeviceWorkflow.shared
    @State private var deletion: DownloadRecord?
    @State private var signingDetails: DownloadRecord?
    @State private var confirmDeleteAll = false
    @State private var batch: [DownloadRecord] = []
    @State private var confirmDeletion = false
    @State private var deletionError = ""
    private enum Shelf: Hashable { case normal, decrypted }
    @State private var shelf: Shelf = .normal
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
                if appData.isDowngrading {
                    Section {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .top, spacing: 12) {
                                Image("GDDownload").font(.title2).foregroundStyle(.tint)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(appData.activeDownloadName.isEmpty ? "Downloading app".localized : appData.activeDownloadName)
                                        .font(.headline)
                                    Text(appData.downloadPhaseLabel.localized).font(.subheadline).foregroundStyle(AppPalette.muted)
                                }
                                Spacer(minLength: 0)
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
                    Picker("Library", selection: $shelf) {
                        Text("Normal IPA").tag(Shelf.normal)
                        Text("Decrypted IPA").tag(Shelf.decrypted)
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
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                        ForEach(records) { record in downloadRow(record) }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 18, trailing: 16))
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
            }
            .navigationTitle("Library")
            .searchable(text: $query, prompt: "Search library")
            .onChange(of: device.busy) { busy in
                if !busy { appData.restoreDownloadedIPA() }
            }
            .onChange(of: shelf) { _ in
                UISelectionFeedbackGenerator().selectionChanged()
            }
            .onChange(of: appData.isDowngrading) { running in
                if running { shelf = .normal; query = "" }
            }
            .navigationBarTitleDisplayMode(.inline)
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AppPalette.canvas)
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
                        } label: { Image("GDMore") }
                        .accessibilityLabel("Library actions")
                    }
                }
                if !embedded { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            }

            .sheet(item:$signingDetails) { record in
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
    private var columns: [GridItem] {
        let count = widthClass == .regular && !typeSize.isAccessibilitySize ? 2 : 1
        return Array(repeating: GridItem(.flexible(), spacing: 20, alignment: .leading), count: count)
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
        Menu {
            Button("Install") { device.install(record) }.disabled(device.busy)
            if let url = record.exportableFileURL {
                ShareLink(item: url) { Label("Export", image: "GDShare") }
            }
            if record.isDecrypted {
                Button("Signing options") { device.install(record,review:true) }
                if record.lastSigning != nil { Button("Signing details") { signingDetails = record } }
            }
            if !record.isDecrypted {
                Button("Decrypt") { device.decrypt(record) }
                Button("Decrypt and install") { device.decrypt(record,install:true) }
            }
            Button("Delete",role:.destructive) { requestDeletion(record) }
        } label: {
            HStack(spacing: 10) {
                LibraryArtwork(record: record)
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.appName).font(.headline).foregroundStyle(.primary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    Text(verbatim: record.version + " · " + record.bundleID)
                        .font(.subheadline).foregroundStyle(AppPalette.muted)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Options for \(record.appName)")
    }

    private func requestDeletion(_ record: DownloadRecord) {
        deletion = record; confirmDeletion = true
    }
}

private struct LibraryArtwork: View {
    let record: DownloadRecord
    var body: some View {
        AsyncImage(url: ArtworkIndex.url(for: record.bundleID)) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            Image(systemName: "app.fill").font(.title).foregroundStyle(Color.accentColor)
                .frame(width: 57, height: 57).background(AppPalette.panel)
        }
        .frame(width: 57, height: 57)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .accessibilityHidden(true)
    }
}

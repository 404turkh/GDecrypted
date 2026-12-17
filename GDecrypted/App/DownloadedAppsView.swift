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
    @State private var confirmDeletion = false
    @State private var deletionError = ""
    private enum Shelf: Hashable { case downloads, signed }
    @State private var shelf: Shelf = .downloads
    @State private var query = ""

    private var matches: [DownloadRecord] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return appData.completedDownloads.filter { record in
            if shelf == .signed && record.lastSigning == nil { return false }
            let fields = [record.appName, record.bundleID, record.version,
                          record.lastSigning?.bundleID ?? "", record.lastSigning?.profileName ?? ""]
            return term.isEmpty || fields.contains { $0.localizedCaseInsensitiveContains(term) }
        }.sorted { lhs, rhs in
            if shelf == .signed {
                return (lhs.lastSigning?.date ?? .distantPast) > (rhs.lastSigning?.date ?? .distantPast)
            }
            return lhs.date > rhs.date
        }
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
                                Image(systemName: "arrow.down.app").font(.title2).foregroundStyle(.tint)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(appData.activeDownloadName.isEmpty ? "Downloading app".localized : appData.activeDownloadName)
                                        .font(.headline)
                                    Text(appData.downloadPhaseLabel.localized).font(.subheadline).foregroundStyle(.secondary)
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
                                Text(device.activityTitle.localized).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Stop", role: .destructive) { device.stopDecryption() }
                                .buttonStyle(.borderless)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        if let progress = device.progress { ProgressView(value:progress) }
                    }
                }
                Section {
                    Picker("Library", selection: $shelf) {
                        Text("Downloads").tag(Shelf.downloads)
                        Text("Signed apps").tag(Shelf.signed)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
                Section {
                    if records.isEmpty {
                        emptyShelf
                    } else {
                        ForEach(records) { record in
                            if shelf == .signed {
                                signedRow(record)
                            } else {
                                downloadRow(record)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text((shelf == .signed ? "Last signature" : "Downloads").localized)
                        Spacer()
                        Text(verbatim: String(records.count)).monospacedDigit()
                    }.textCase(nil).font(.subheadline.weight(.semibold))
                }
                if shelf == .downloads && query.isEmpty && (!appData.completedDownloads.isEmpty || appData.downloadedIPAURL != nil) {
                    Section {
                        Button("Delete all downloads", role: .destructive) { confirmDeleteAll = true }
                            .disabled(appData.isDowngrading)
                    }
                }
            }
            .glassCanvas()
            .navigationTitle("Library")
            .searchable(text: $query, prompt: "Name, version or bundle ID")
            .onChange(of: device.busy) { busy in
                if !busy { appData.restoreDownloadedIPA() }
            }
            .onChange(of: shelf) { _ in
                UISelectionFeedbackGenerator().selectionChanged()
            }
            .onChange(of: appData.isDowngrading) { running in
                if running { shelf = .downloads; query = "" }
            }
            .navigationBarTitleDisplayMode(embedded ? .large : .inline)
            .listStyle(.insetGrouped)
            .toolbar {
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
            .alert("Delete all downloads?", isPresented: $confirmDeleteAll) {
                Button("Delete all", role: .destructive) {
                    do {
                        try withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                            try appData.deleteAllDownloads()
                        }
                    } catch {
                        deletionError = String(format: "Could not delete all downloads (code %lld).".localized, Int64((error as NSError).code))
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("All downloaded IPAs will be removed. Installed apps, favourites and your Apple account will stay unchanged.")
            }
            .alert("Could not delete download", isPresented: Binding(
                get: { !deletionError.isEmpty }, set: { if !$0 { deletionError = "" } })) {
                    Button("OK") { deletionError = "" }
                } message: { Text(deletionError) }
            .onAppear { appData.restoreDownloadedIPA() }
        }
    }
    private var emptyShelf: some View {
        let signed = shelf == .signed
        return LibraryPlaceholder(
            icon: !query.isEmpty ? "magnifyingglass" : (signed ? "checkmark.seal" : "tray"),
            title: (!query.isEmpty ? "No apps found" : (signed ? "No signed apps" : "No downloads")).localized,
            detail: (!query.isEmpty ? "Try another search." : (signed ? "Signing details appear here." : "Downloaded apps appear here.")).localized
        )
    }

    @ViewBuilder private func signedRow(_ record: DownloadRecord) -> some View {
        if let summary = record.lastSigning {
            Button { signingDetails = record } label: {
                HStack(spacing: 9) {
                    LibraryArtwork(record: record, signed: true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.appName).font(.headline).lineLimit(2)
                        Text(summary.bundleID).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        Label {
                            Text(summary.date, style: .date)
                        } icon: { Image(systemName: "clock") }
                        .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.secondary)
                }.padding(.vertical, 6)
            }.buttonStyle(GlassRowStyle())
        }
    }

    private func downloadRow(_ record: DownloadRecord) -> some View {
        let stacked = widthClass == .compact || typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            HStack(spacing: 12) {
                LibraryArtwork(record: record, signed: false)
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.appName).font(.headline).lineLimit(2)
                    Text(record.bundleID).font(.subheadline).lineLimit(1).foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        Text(record.version).monospacedDigit()
                        Label((record.isDecrypted ? "Decrypted" : "Encrypted").localized,
                              systemImage: record.isDecrypted ? "lock.open" : "lock")
                    }.font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                if stacked { Spacer(minLength: 0) }
                Button("Install") { device.install(record) }
                    .glassControl(prominent: true)
                    .disabled(device.busy)
                Menu {
                    if let url = record.exportableFileURL {
                        ShareLink(item: url) { Label("Export", systemImage: "square.and.arrow.up") }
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
                } label: { Image(systemName:"ellipsis.circle").symbolRenderingMode(.hierarchical).font(.title2).frame(width:44,height:44) }
                    .accessibilityLabel("Options for \(record.appName)")
            }
        }
        .padding(.vertical, 6)
        .swipeActions(allowsFullSwipe:false) {
            Button { requestDeletion(record) } label: { Label("Delete",systemImage:"trash") }.tint(.red)
        }
    }
    private func requestDeletion(_ record: DownloadRecord) {
        deletion = record; confirmDeletion = true
    }
}

private struct LibraryArtwork: View {
    let record: DownloadRecord
    let signed: Bool
    var body: some View {
        AsyncImage(url: ArtworkIndex.url(for: record.bundleID)) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            Image(systemName: "app.fill").font(.title).foregroundStyle(Color.accentColor)
                .frame(width: 57, height: 57).background(Color.accentColor.opacity(0.10))
        }
        .frame(width: 57, height: 57)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            if signed {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(.white, Color.accentColor)
                    .symbolRenderingMode(.palette).background(Circle().fill(Color(uiColor: .secondarySystemGroupedBackground)))
            }
        }
        .accessibilityHidden(true)
    }
}

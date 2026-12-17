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
                    HStack(spacing: 4) {
                        shelfButton(.normal, "Normal IPA", "GDLock")
                        shelfButton(.decrypted, "Decrypted IPA", "GDOpen")
                    }
                    .padding(4)
                    .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 16))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
                Section {
                    if records.isEmpty {
                        emptyShelf
                    } else {
                        ForEach(records) { record in downloadRow(record) }
                    }
                } header: {
                    HStack {
                        Text((shelf == .decrypted ? "Decrypted IPA" : "Normal IPA").localized)
                        Spacer()
                        Text(verbatim: String(records.count)).monospacedDigit()
                    }.textCase(nil).font(.subheadline.weight(.semibold))
                }
                if query.isEmpty && !records.isEmpty {
                    Section {
                        Button("Delete this list", role: .destructive) { batch = records; confirmDeleteAll = true }
                            .disabled(appData.isDowngrading || device.busy)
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
                if running { shelf = .normal; query = "" }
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
    private func shelfButton(_ value: Shelf, _ title: LocalizedStringKey, _ image: String) -> some View {
        let active = shelf == value
        return Button { shelf = value } label: {
            HStack(spacing: 6) {
                Image(image).resizable().scaledToFit().frame(width: 20, height: 20)
                    .foregroundStyle(active ? Color.accentColor : Color.secondary).accessibilityHidden(true)
                Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 4).padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(active ? Color(uiColor: .secondarySystemGroupedBackground) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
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
        let stacked = widthClass == .compact || typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            HStack(spacing: 12) {
                LibraryArtwork(record: record)
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.appName).font(.headline).lineLimit(2)
                    Text(record.bundleID).font(.subheadline).lineLimit(1).foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        Text(record.version).monospacedDigit()
                        Label((record.isDecrypted ? "Decrypted" : "Encrypted").localized,
                              image: record.isDecrypted ? "GDOpen" : "GDLock")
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
                } label: { Image("GDMore").font(.title2).frame(width:44,height:44) }
                    .accessibilityLabel("Options for \(record.appName)")
            }
        }
        .padding(.vertical, 6)
        .swipeActions(allowsFullSwipe:false) {
            Button { requestDeletion(record) } label: { Label("Delete",image: "GDTrash") }.tint(.red)
        }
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
                .frame(width: 57, height: 57).background(Color.accentColor.opacity(0.10))
        }
        .frame(width: 57, height: 57)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .accessibilityHidden(true)
    }
}

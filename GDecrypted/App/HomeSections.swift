import SwiftUI

struct HomeSections: View {
    @EnvironmentObject private var data: AppData
    let recent: [String]
    let search: (String) -> Void
    let clear: () -> Void

    var body: some View {
        Section {
            shortcut("Library", "arrow.down.circle.fill", data.completedDownloads.count, .downloads)
            shortcut("Favourites", "star.fill", data.favourites.count, .favourites)
            Button { data.selectedTab = .account } label: {
                HStack(spacing: 12) {
                    SymbolTile(name: "person.crop.circle.fill")
                    Text("Account")
                    Spacer()
                    Text((data.isAuthenticated ? "Signed in" : "Sign in").localized)
                        .font(.subheadline).foregroundStyle(.secondary)
                    Image(systemName: "chevron.forward").font(.footnote).foregroundStyle(.tertiary)
                }
            }.buttonStyle(GlassRowStyle())
        }.listRowBackground(AppPalette.panel)
        if data.isDowngrading {
            Section {
                Button { data.selectedTab = .downloads } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(data.activeDownloadName.isEmpty ? "Downloading app".localized : data.activeDownloadName,
                                  systemImage: "arrow.down.circle")
                                .font(.headline).lineLimit(2)
                            Spacer()
                            Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                        }
                        ProgressView(value: min(max(data.downgradeProgress, 0), 1))
                        Text(data.downloadPhaseLabel.localized).font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 6)
                }.buttonStyle(GlassRowStyle())
            }
        }
        if !data.favourites.isEmpty {
            Section("Favourites") {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(data.favourites) { app in
                            Button {
                                data.openAppSelection(app.appLink, country: app.catalogCountry ?? data.accountCountry)
                            } label: {
                                VStack(alignment: .leading, spacing: 10) {
                                    FavouriteArtwork(app: app)
                                    Text(app.appName).font(.subheadline.weight(.semibold)).lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(14).frame(width: 152, alignment: .leading)
                                .background(AppPalette.panel,
                                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }.buttonStyle(.plain)
                            .disabled(data.isDowngrading || data.storeRequestCount > 0)
                        }
                    }
                }
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
        }
        if !data.completedDownloads.isEmpty {
            Section("Library") {
                ForEach(data.completedDownloads.prefix(3)) { record in
                    Button { data.selectedTab = .downloads } label: {
                        HStack(spacing: 12) {
                            LibraryArtwork(record: record)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(record.appName).font(.headline).lineLimit(2)
                                Text(record.version + " · " + (record.isDecrypted ? "Decrypted IPA" : "Normal IPA").localized)
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.forward").font(.footnote).foregroundStyle(.tertiary)
                        }
                    }.buttonStyle(GlassRowStyle())
                }
            }.listRowBackground(AppPalette.panel)
        }
        if !recent.isEmpty {
            Section {
                ForEach(recent, id: \.self) { term in
                    Button { search(term) } label: {
                        HStack {
                            Label(term, systemImage: "clock").lineLimit(1)
                            Spacer()
                            Image(systemName: "arrow.up.left").font(.footnote).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(GlassRowStyle())
                }
            } header: {
                HStack {
                    Text("Recent searches")
                    Spacer()
                    Button("Clear", action: clear).textCase(nil).frame(minHeight: 44)
                }
            }
        }
    }

    private func shortcut(_ title: LocalizedStringKey, _ icon: String, _ count: Int, _ tab: AppTab) -> some View {
        Button { data.selectedTab = tab } label: {
            HStack(spacing: 12) {
                SymbolTile(name: icon)
                Text(title)
                Spacer()
                Text(verbatim: String(count)).font(.caption.weight(.medium)).monospacedDigit()
                    .foregroundStyle(.secondary).padding(.horizontal, 9).padding(.vertical, 4)
                    .background(AppPalette.counter, in: Capsule())
                Image(systemName: "chevron.forward").font(.footnote).foregroundStyle(.tertiary)
            }
        }.buttonStyle(GlassRowStyle())
    }
}

struct FavouriteArtwork: View {
    let app: FavouriteApp
    var size: CGFloat = 46
    @State private var artwork: URL?

    var body: some View {
        AsyncImage(url: artwork) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            Image(systemName: "app.fill").font(.title).foregroundStyle(.secondary)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .accessibilityHidden(true)
        .task(id: app.bundleId) {
            artwork = nil
            guard var url = URLComponents(string: "https://itunes.apple.com/lookup") else { return }
            url.queryItems = [URLQueryItem(name: "bundleId", value: app.bundleId),
                              URLQueryItem(name: "country", value: app.catalogCountry ?? "us")]
            guard let endpoint = url.url else { return }
            do {
                let (bytes, _) = try await URLSession.shared.data(from: endpoint)
                let response = try JSONDecoder().decode(ITunesSearchResponse.self, from: bytes)
                guard !Task.isCancelled, let item = response.results.first(where: { $0.bundleId == app.bundleId }),
                      let image = URL(string: item.artworkUrl100), image.scheme == "https" else { return }
                artwork = image
            } catch { return }
        }
    }
}

struct CatalogPreview: View {
    let item: ITunesApp
    let choose: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        AsyncImage(url: URL(string: item.artworkUrl100)) { icon in
                            icon.resizable().scaledToFit()
                        } placeholder: { Image(systemName: "app").font(.largeTitle) }
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.trackName).font(.title3.bold())
                            Text(item.artistName).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 8)
                    if let version = item.version { LabeledContent("Version", value: version) }
                    if let bytes = item.fileSizeBytes.flatMap({ Int64($0) }) {
                        LabeledContent("Size", value: ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                    }
                    if let bundle = item.bundleId {
                        LabeledContent("Bundle ID", value: bundle).textSelection(.enabled)
                    }
                }
                Section {
                    Button(action: choose) {
                        Label("Choose version", systemImage: "arrow.down.circle").frame(maxWidth: .infinity, minHeight: 34)
                    }.glassControl(prominent: true).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
            }
            .glassCanvas().navigationTitle("App Info").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.fraction(0.7), .large])
        .presentationDragIndicator(.visible)
    }
}

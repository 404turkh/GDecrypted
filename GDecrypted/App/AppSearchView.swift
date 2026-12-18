import UIKit
import SwiftUI
import MapleSAP

struct ITunesSearchResponse: Codable {
    let resultCount: Int
    let results: [ITunesApp]
}
struct ITunesApp: Codable, Identifiable {
    var id: Int { trackId }
    let trackId: Int
    let trackName: String
    let trackViewUrl: String
    let artworkUrl100: String
    let artistName: String
    var bundleId: String?
    var version: String?
    var fileSizeBytes: String?
    let primaryGenreName: String?
}

struct AppSearchView: View {
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    var embedded = false
    var dashboard = false
    @State private var preview: ITunesApp?
    @State private var pendingLink: String?
    @AppStorage("recentAppNames") private var history = Data()
    @FocusState private var focused: Bool
    private var recent: [String] {
        (try? JSONDecoder().decode([String].self, from: history)) ?? []
    }

    private func remember(_ term: String) {
        guard !term.isEmpty, !term.contains("://"), term.count <= 90 else { return }
        let names = [term] + recent.filter { $0.localizedCaseInsensitiveCompare(term) != .orderedSame }
        history = (try? JSONEncoder().encode(Array(names.prefix(6)))) ?? Data()
    }
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appData: AppData
    @State private var query = ""
    @State private var results: [ITunesApp] = []
    @State private var isSearching = false
    @State private var searchError = ""
    @State private var searchTask: Task<Void, Never>?
    @State private var showRegion = false

    private var directInput: Bool {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return !extractAppId(from: value).isEmpty ||
            (value.contains(".") && !value.contains(" ") && !value.contains(":") && value.split(separator: ".").count >= 3)
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Image("GDSearch").foregroundStyle(.primary).font(.body.weight(.semibold))
                        TextField("App name, link, ID or bundle ID", text: $query, prompt: Text("App name, link, ID or bundle ID").foregroundColor(AppPalette.muted))
                            .autocorrectionDisabled().textInputAutocapitalization(.never)
                            .focused($focused)
                            .submitLabel(directInput ? .go : .search)
                            .onSubmit { if directInput { choose(query) } else { remember(query) } }
                        if !query.isEmpty {
                            Button { query = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44) }
                                .buttonStyle(.borderless).accessibilityLabel("Clear search")
                        }
                    }
                    .frame(minHeight: 44)
                    .padding(.horizontal, 16)
                    .searchSurface()
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                    if directInput {
                        Button { choose(query) } label: { Label("Choose version", image: "GDDownload") }
                            .glassControl(prominent: true)
                            .disabled(appData.isDowngrading || appData.storeRequestCount > 0)
                    }
                } footer: {
                    if appData.catalogCountry != appData.accountCountry {
                        Text("Browsing \(regionName(appData.catalogCountry)). Apple decides download access for your account (\(appData.accountCountry.uppercased())).")
                    }
                }
                if dashboard && query.isEmpty {
                    HomeSections(recent: recent, search: { query = $0 }, clear: { history = Data() })
                } else if isSearching {
                    HStack(spacing: 12) { ProgressView(); Text("Searching App Store…").foregroundStyle(.secondary) }
                } else if !searchError.isEmpty {
                    Section {
                        Text(searchError.localized).foregroundStyle(.secondary)
                        Button("Try again") { triggerSearch() }
                    }
                } else if results.isEmpty && !directInput {
                    LibraryPlaceholder(
                        icon: query.isEmpty ? "square.grid.2x2.fill" : "magnifyingglass",
                        title: (query.isEmpty ? "Search App Store" : "No apps found").localized,
                        detail: (query.isEmpty ? "Find an app, then choose the version to download or install." : "Try another name or region.").localized
                    )
                    .listRowBackground(Color.clear)
                }
                ForEach(results) { app in
                    Button {
                        if embedded {
                            focused = false
                            remember(query)
                            ArtworkIndex.save(app)
                            preview = app
                        } else { choose(app.trackViewUrl) }
                    } label: {
                        HStack(spacing: 12) {
                            AsyncImage(url: URL(string: app.artworkUrl100)) { image in
                                image.resizable().aspectRatio(contentMode: .fit)
                            } placeholder: { Image(systemName: "app").foregroundStyle(.secondary) }
                            .frame(width: 54, height: 54).clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(app.trackName).font(.headline).lineLimit(2).foregroundStyle(.primary)
                                Text(app.artistName).font(.subheadline).foregroundStyle(.secondary)
                                if let genre = app.primaryGenreName { Text(genre).font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer(minLength: 0)
                            if typeSize.isAccessibilitySize || widthClass == .compact {
                                Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(.tertiary)
                            } else {
                                Text("Details").font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                                    .padding(.horizontal, 15).padding(.vertical, 8)
                                    .background(Color.accentColor.opacity(0.11), in: Capsule())
                                    .fixedSize()
                            }
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(GlassRowStyle())
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .disabled(appData.isDowngrading || appData.storeRequestCount > 0)
                }
                if appData.isDowngrading && !(dashboard && query.isEmpty) {
                    Section {
                        Button { appData.selectedTab = .downloads } label: {
                            Label("View download progress", image: "GDDownload")
                        }
                    }
                }
            }
            .glassCanvas()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle((dashboard && query.isEmpty ? "Home" : "App Store").localized)
            .navigationBarTitleDisplayMode(embedded ? .large : .inline)
            .toolbar {
                if !embedded { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showRegion = true } label: {
                        Label(appData.catalogCountry.uppercased(), image: "GDWorld").labelStyle(.titleAndIcon)
                    }
                    .accessibilityLabel("Catalog region: \(regionName(appData.catalogCountry))")
                }
            }
            .sheet(item: $preview, onDismiss: {
                if let link = pendingLink {
                    pendingLink = nil
                    choose(link)
                }
            }) { item in
                CatalogPreview(item: item) {
                    pendingLink = item.trackViewUrl
                    preview = nil
                }
            }
            .sheet(isPresented: $showRegion) { CatalogRegionView() }
            .onChange(of: query) { _ in triggerSearch() }
            .onChange(of: appData.catalogCountry) { _ in triggerSearch() }
            .onAppear { if results.isEmpty { triggerSearch() } }
            .onDisappear { searchTask?.cancel(); isSearching = false }
        }
    }
    private func choose(_ input: String) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if embedded { appData.openAppSelection(input.trimmingCharacters(in: .whitespacesAndNewlines)) }
        else { appData.appLink = input; dismiss() }
    }
    private func triggerSearch() {
        searchTask?.cancel()
        results = []; searchError = ""; isSearching = false
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty, !directInput else { return }
        let country = appData.catalogCountry
        isSearching = true
        searchTask = Task {
            do {
                try await Task.sleep(nanoseconds: 300_000_000)
                var components = URLComponents(string: "https://itunes.apple.com/search")!
                components.queryItems = [URLQueryItem(name: "term", value: term), URLQueryItem(name: "entity", value: "software"), URLQueryItem(name: "limit", value: "25"), URLQueryItem(name: "country", value: country)]
                guard let url = components.url else { throw URLError(.badURL) }
                let (data, response) = try await URLSession.shared.data(from: url)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw URLError(.badServerResponse)
                }
                results = try JSONDecoder().decode(ITunesSearchResponse.self, from: data).results
                isSearching = false
            } catch {
                guard !Task.isCancelled, (error as? URLError)?.code != .cancelled else { return }
                searchError = "Could not search App Store. Check your connection and try again."
                isSearching = false
            }
        }
    }
}

private func regionName(_ code: String) -> String {
    Locale(identifier: LanguagePreference.selected.rawValue).localizedString(forRegionCode: code.uppercased()) ?? code.uppercased()
}

private struct CatalogRegionView: View {
    @EnvironmentObject var appData: AppData
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    private var countries: [String] {
        Storefront.catalogCountries.sorted { regionName($0).localizedStandardCompare(regionName($1)) == .orderedAscending }
            .filter { query.isEmpty || regionName($0).localizedCaseInsensitiveContains(query) || $0.localizedCaseInsensitiveContains(query) }
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    row("", name: "Use account region".localized + " (\(appData.accountCountry.uppercased()))")
                } footer: {
                    Text("Search and resolve versions in this catalog. You can try downloading with your current account; Apple decides license availability. This does not change your Apple account region.")
                }
                Section("Catalogs") {
                    ForEach(countries, id: \.self) { country in row(country, name: regionName(country)) }
                }
            }
            .glassCanvas()
            .searchable(text: $query, prompt: "Country or region")
            .navigationTitle("Catalog region").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
    private func row(_ code: String, name: String) -> some View {
        Button {
            appData.catalogRegion = code
            dismiss()
        } label: {
            HStack {
                Text(name).foregroundStyle(.primary)
                Spacer()
                if code == appData.catalogRegion { Image(systemName: "checkmark") }
            }
        }
    }
}

// Only retain public artwork paths, never signed download links or search terms.
enum ArtworkIndex {
    private static let key = "catalog.artwork.v1"
    private static var paths: [String: String] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
    }

    static func url(for bundle: String) -> URL? {
        guard let path = paths[bundle] else { return nil }
        return URL(string: path)
    }

    static func save(_ item: ITunesApp) {
        guard let bundle = item.bundleId, !bundle.isEmpty,
              let url = URL(string: item.artworkUrl100), url.scheme == "https",
              url.host?.lowercased().hasSuffix(".mzstatic.com") == true,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return }
        var next = paths
        if next.count >= 250, next[bundle] == nil, let victim = next.keys.first {
            next.removeValue(forKey: victim)
        }
        next[bundle] = url.absoluteString
        UserDefaults.standard.set(next, forKey: key)
    }
}

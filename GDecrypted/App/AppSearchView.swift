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
    @AppStorage("catalog.tablet") private var tablet = false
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
                        Image(systemName: "magnifyingglass").foregroundStyle(.primary).font(.body.weight(.semibold))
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
                        Button { choose(query) } label: { Label("Choose version", systemImage: "arrow.down.circle") }
                            .glassControl(prominent: true)
                            .disabled(appData.isDowngrading || appData.storeRequestCount > 0)
                    }
                    CatalogFilters(tablet: $tablet, region: { showRegion = true })
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                } footer: {
                    if appData.catalogCountry != appData.accountCountry {
                        Text("Browsing \(regionName(appData.catalogCountry)). Apple decides download access for your account (\(appData.accountCountry.uppercased())).")
                    }
                }
                if query.isEmpty {
                    Section("Discover") {
                        ForEach(StoreChart.allCases, id: \.self) { chart in
                            NavigationLink {
                                ChartBrowser(chart: chart, tablet: $tablet, open: { choose($0, country: appData.catalogCountry) })
                            } label: {
                                Label {
                                    Text(chart.title.localized).font(.body.weight(.medium))
                                } icon: {
                                    Image(systemName: chart.icon).foregroundStyle(.primary)
                                }
                                .frame(minHeight: 36)
                            }
                        }
                    }.listRowBackground(AppPalette.panel)
                    if dashboard {
                        HomeSections(recent: recent, search: { query = $0 }, clear: { history = Data() })
                    }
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
                        } else { choose(app.trackViewUrl, country: appData.catalogCountry) }
                    } label: {
                        StoreCard(app: app, rank: nil)
                    }
                    .buttonStyle(.plain)
                    .storeRow()
                    .disabled(appData.isDowngrading || appData.storeRequestCount > 0)
                }
                if appData.isDowngrading && !(dashboard && query.isEmpty) {
                    Section {
                        Button { appData.selectedTab = .downloads } label: {
                            Label("View download progress", systemImage: "arrow.down.circle")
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
                    if embedded {
                        Button { appData.selectedTab = .account } label: {
                            Label("Account", systemImage: "person.crop.circle.fill").foregroundStyle(.secondary)
                        }
                    } else {
                        Button { showRegion = true } label: { Label("Catalog region", systemImage: "globe") }
                    }
                }
            }
            .sheet(item: $preview, onDismiss: {
                if let link = pendingLink {
                    pendingLink = nil
                    choose(link, country: appData.catalogCountry)
                }
            }) { item in
                CatalogPreview(item: item) {
                    pendingLink = item.trackViewUrl
                    preview = nil
                }
            }
            .sheet(isPresented: $showRegion) { CatalogRegionView() }
            .onChange(of: tablet) { _ in triggerSearch() }
            .onChange(of: query) { _ in triggerSearch() }
            .onChange(of: appData.catalogCountry) { _ in triggerSearch() }
            .onAppear { if results.isEmpty { triggerSearch() } }
            .onDisappear { searchTask?.cancel(); isSearching = false }
        }
    }
    private func choose(_ input: String, country: String? = nil) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if embedded { appData.openAppSelection(input.trimmingCharacters(in: .whitespacesAndNewlines), country: country) }
        else { appData.appLink = input; appData.selectedCatalogCountry = country ?? appData.catalogCountry; dismiss() }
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
                components.queryItems = [URLQueryItem(name: "term", value: term), URLQueryItem(name: "entity", value: tablet ? "iPadSoftware" : "software"), URLQueryItem(name: "limit", value: "25"), URLQueryItem(name: "country", value: country)]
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

private struct CatalogFilters: View {
    @EnvironmentObject var data: AppData
    @Binding var tablet: Bool
    let region: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    Button("Use account region") { data.catalogRegion = "" }
                    ForEach(["tr","us","gb","cn","hk","tw","jp","sg","ca","au","kr","de","fr"].filter {
                        Storefront.catalogCountries.contains($0)
                    }, id: \.self) { code in
                        Button {
                            data.catalogRegion = code
                        } label: {
                            if data.catalogCountry == code {
                                Label(regionName(code), systemImage: "checkmark")
                            } else { Text(regionName(code)) }
                        }
                    }
                    Divider()
                    Button(action: region) { Label("Country or region", systemImage: "magnifyingglass") }
                } label: {
                    chip(regionName(data.catalogCountry), "globe")
                }
                Menu {
                    Picker("App Store", selection: $tablet) {
                        Text(verbatim: "iOS").tag(false)
                        Text(verbatim: "iPadOS").tag(true)
                    }
                } label: {
                    chip(tablet ? "iPadOS" : "iOS", tablet ? "ipad" : "iphone")
                }
            }.buttonStyle(.borderless).foregroundStyle(.primary)
        }
    }

    private func chip(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(title)
            Image(systemName: "chevron.down").font(.caption2.bold())
        }
        .font(.subheadline.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 7)
        .background(AppPalette.panel, in: Capsule()).frame(minHeight: 44)
    }
}

private struct StoreCard: View {
    let app: ITunesApp
    let rank: Int?
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let layout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            AsyncImage(url: URL(string: app.artworkUrl100)) { image in
                image.resizable().scaledToFit()
            } placeholder: { Image(systemName: "app").font(.title).foregroundStyle(.secondary) }
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.trackName).font(.headline).lineLimit(2)
                Text([rank.map { String($0) }, app.primaryGenreName ?? app.artistName]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary)
                if let bytes = app.fileSizeBytes.flatMap({ Int64($0) }) {
                    Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                        .font(.caption).foregroundStyle(.secondary)
                }
                if rank == nil && app.primaryGenreName != nil {
                    Text(app.artistName).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text("Details").font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(AppPalette.selection, in: Capsule()).layoutPriority(1)
                Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary)
            }
        }
        .padding(15)
        .background(AppPalette.panel, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .contentShape(Rectangle())
    }
}

private extension View {
    func storeRow() -> some View {
        listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
            .listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
}

private enum StoreChart: String, CaseIterable, Hashable {
    case free, paid, grossing
    var title: String {
        switch self {
        case .free: return "Top Free"
        case .paid: return "Top Paid"
        case .grossing: return "Top Grossing"
        }
    }
    var icon: String {
        switch self {
        case .free: return "arrow.down.square"
        case .paid: return "dollarsign.circle"
        case .grossing: return "chart.line.uptrend.xyaxis"
        }
    }
}

private struct RankedApp: Identifiable {
    let rank: Int
    let app: ITunesApp
    var id: Int { app.trackId }
}

private struct ChartRequest: Hashable {
    let country: String
    let tablet: Bool
    let chart: StoreChart
    let genre: Int

    private func fetch(_ address: String) async throws -> Data {
        guard let url = URL(string: address) else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    func load() async throws -> [RankedApp] {
        let kind = "top" + chart.rawValue + (tablet ? "ipadapplications" : "applications")
        let filter = genre == 0 ? "" : "/genre=\(genre)"
        let rss = try await fetch("https://itunes.apple.com/\(country)/rss/\(kind)/limit=100\(filter)/json")
        typealias Object = [String: Any]
        guard let root = try JSONSerialization.jsonObject(with: rss) as? Object,
              let feed = root["feed"] as? Object else { throw URLError(.cannotParseResponse) }
        let entries: [Object]
        if let list = feed["entry"] as? [Object] { entries = list }
        else if let single = feed["entry"] as? Object { entries = [single] }
        else { return [] }
        var ranks = [Int: Int]()
        var ids = [String]()
        for (index, entry) in entries.enumerated() {
            guard let id = entry["id"] as? Object, let attrs = id["attributes"] as? Object,
                  let raw = attrs["im:id"] as? String, let number = Int(raw),
                  number > 0, ranks[number] == nil else { continue }
            ranks[number] = index + 1
            ids.append(String(number))
        }
        guard !ids.isEmpty else { return [] }
        let lookup = try await fetch("https://itunes.apple.com/lookup?country=\(country)&id=\(ids.joined(separator: ","))&limit=100")
        let items = try JSONDecoder().decode(ITunesSearchResponse.self, from: lookup).results
        var rows = [RankedApp]()
        for app in items {
            if let rank = ranks.removeValue(forKey: app.trackId) {
                rows.append(RankedApp(rank: rank, app: app))
            }
        }
        return rows.sorted { $0.rank < $1.rank }
    }
}

private struct ChartBrowser: View {
    @EnvironmentObject var data: AppData
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var chart: StoreChart
    @Binding var tablet: Bool
    let open: (String) -> Void
    @State private var genre = 0
    @State private var rows: [RankedApp] = []
    @State private var loading = true
    @State private var region = false
    @State private var retry = 0
    @State private var preview: ITunesApp?
    @State private var pending: String?
    private var request: ChartRequest {
        ChartRequest(country: data.catalogCountry, tablet: tablet, chart: chart, genre: genre)
    }
    private var selector: some View {
        Picker("Discover", selection: $chart) {
            ForEach(StoreChart.allCases, id: \.self) { kind in
                Text(kind.title.localized).tag(kind)
            }
        }
    }
    var body: some View {
        List {
            if width == .compact || typeSize.isAccessibilitySize {
                selector.pickerStyle(.menu)
            } else {
                selector.pickerStyle(.segmented).storeRow()
            }
            CatalogFilters(tablet: $tablet, region: { region = true }).storeRow()
            Picker("Category", selection: $genre) {
                Text("All").tag(0)
                Text("Games").tag(6014)
                Text("Education").tag(6017)
                Text("Entertainment").tag(6016)
                Text("Productivity").tag(6007)
                Text("Utilities").tag(6002)
            }
            if loading {
                ProgressView().frame(maxWidth: .infinity).storeRow()
            } else if rows.isEmpty {
                Section {
                    Text("Store lookup failed. Please try again.").foregroundStyle(.secondary)
                    Button("Try again") { retry += 1 }
                }
            } else {
                ForEach(rows) { item in
                    Button {
                        ArtworkIndex.save(item.app)
                        preview = item.app
                    } label: { StoreCard(app: item.app, rank: item.rank) }
                    .buttonStyle(.plain).storeRow()
                    .disabled(data.isDowngrading || data.storeRequestCount > 0)
                }
            }
        }
        .glassCanvas()
        .navigationTitle(chart.title.localized)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $region) { CatalogRegionView() }
        .sheet(item: $preview, onDismiss: {
            if let link = pending { pending = nil; open(link) }
        }) { item in
            CatalogPreview(item: item) { pending = item.trackViewUrl; preview = nil }
        }
        .task(id: Reload(request: request, retry: retry)) {
            let target = request
            rows = []
            loading = true
            let next = (try? await target.load()) ?? []
            guard !Task.isCancelled, request == target else { return }
            rows = next
            loading = false
        }
    }
    private struct Reload: Equatable {
        let request: ChartRequest
        let retry: Int
    }
}

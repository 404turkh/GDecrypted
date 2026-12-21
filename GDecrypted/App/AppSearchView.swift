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
    var price: Double?
    var minimumOsVersion: String?
}

struct AppSearchView: View {
    @AppStorage("catalog.tablet") private var tablet = false
    var embedded = false
    var dashboard = false
    @State private var preview: ITunesApp?
    @State private var pendingLink: String?
    @AppStorage("recentAppNames") private var history = Data()
    @State private var collapsed = false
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
    @State private var filters = CatalogOptions()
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
                    if embedded {
                        ScreenHeading(title: dashboard && query.isEmpty ? "Home" : "App Store", collapsed: $collapsed) {
                            appData.selectedTab = .account
                        }
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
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
                    .padding(.leading, 14).padding(.trailing, 6)
                    .searchSurface()
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                    if directInput {
                        Button { choose(query) } label: { Label("Choose version", systemImage: "arrow.down.circle") }
                            .glassControl(prominent: true)
                            .disabled(appData.isDowngrading || appData.storeRequestCount > 0)
                    }
                    CatalogFilters(tablet: $tablet, region: { showRegion = true }, filters: $filters, genres: Array(Set(results.compactMap(\.primaryGenreName))).sorted())
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 8, trailing: 0))
                } footer: {
                    if appData.catalogCountry != appData.accountCountry {
                        Text("Browsing \(regionName(appData.catalogCountry)). Apple decides download access for your account (\(appData.accountCountry.uppercased())).")
                    }
                }.listRowSeparator(.hidden).listRowBackground(Color.clear)
                if query.isEmpty {
                    Section {
                        ForEach(StoreChart.allCases, id: \.self) { chart in
                            NavigationLink {
                                ChartBrowser(chart: chart, tablet: $tablet, open: { choose($0, country: appData.catalogCountry) })
                            } label: {
                                Label {
                                    Text(chart.title.localized).font(.body.weight(.medium))
                                } icon: {
                                    Image(systemName: chart.icon).foregroundStyle(.primary)
                                }
                            }
                        }
                    } header: {
                        Text("Discover").font(.title3.bold()).foregroundStyle(.primary).textCase(nil)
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
                        icon: "magnifyingglass",
                        title: "No apps found".localized,
                        detail: "Try another name or region.".localized
                    )
                    .listRowBackground(Color.clear)
                }
                if !results.isEmpty && !results.contains(where: filters.matches) { Text("No apps found") }
                ForEach(results.filter(filters.matches)) { app in
                    Section {
                        StoreCard(app: app, rank: nil, details: {
                            focused = false
                            remember(query)
                            ArtworkIndex.save(app)
                            if embedded { preview = app }
                            else { choose(app.trackViewUrl, country: appData.catalogCountry) }
                        }, download: {
                            remember(query)
                            ArtworkIndex.save(app)
                            choose(app.trackViewUrl, country: appData.catalogCountry)
                        })
                    }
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
            .navigationTitle(embedded && !collapsed ? "" : (dashboard && query.isEmpty ? "Home" : "App Store").localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !embedded {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showRegion = true } label: { Label("Catalog region", systemImage: "globe") }
                    }
                } else if collapsed {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { appData.selectedTab = .account } label: {
                            Label("Account", systemImage: "person.crop.circle.fill")
                        }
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

private struct CatalogOptions: Equatable {
    var genre = ""
    var price = 0
    var limit = 0
    var compatible = false

    func matches(_ item: ITunesApp) -> Bool {
        if !genre.isEmpty && item.primaryGenreName != genre { return false }
        if price == 1 && item.price != 0 { return false }
        if price == 2 && (item.price ?? 0) <= 0 { return false }
        if limit > 0 {
            guard let bytes = Int(item.fileSizeBytes ?? ""), bytes <= limit * 1_000_000 else { return false }
        }
        if compatible {
            guard let os = item.minimumOsVersion, UIDevice.current.systemVersion.compare(os, options: .numeric) != .orderedAscending else { return false }
        }
        return true
    }
}

private struct CatalogFilters: View {
    @EnvironmentObject var data: AppData
    @Binding var tablet: Bool
    let region: () -> Void
    @Binding var filters: CatalogOptions
    let genres: [String]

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
                Menu {
                    Picker("Category", selection: $filters.genre) {
                        Text("All").tag("")
                        ForEach(genres, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Price", selection: $filters.price) {
                        Text("All").tag(0)
                        Text("Free").tag(1)
                        Text("Paid").tag(2)
                    }
                    Picker("Size", selection: $filters.limit) {
                        Text("All").tag(0)
                        ForEach([50, 100, 250, 500, 1000], id: \.self) { Text(verbatim: "\($0) MB").tag($0) }
                    }
                    Toggle("Compatible OS", isOn: $filters.compatible)
                    Button("Reset") { filters = CatalogOptions() }
                } label: {
                    chip("Filters".localized, filters == CatalogOptions() ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                }
            }.buttonStyle(.borderless).foregroundStyle(.primary)
        }
    }

    private func chip(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.caption.weight(.semibold))
            Text(title)
            Image(systemName: "chevron.down").font(.caption2.bold())
        }
        .font(.subheadline.weight(.medium)).padding(.horizontal, 12).frame(minHeight: 32)
        .background(AppPalette.panel, in: Capsule())
        .overlay(Capsule().stroke(Color(uiColor: .separator), lineWidth: 0.5))
        .frame(minHeight: 44).contentShape(Rectangle())
    }
}

private struct StoreCard: View {
    @EnvironmentObject private var data: AppData
    let app: ITunesApp
    let rank: Int?
    let details: () -> Void
    let download: () -> Void
    @Environment(\.dynamicTypeSize) private var size

    private var facts: String {
        var parts: [String] = []
        if rank == nil, let version = app.version, !version.isEmpty { parts.append("v" + version) }
        if let bytes = app.fileSizeBytes.flatMap({ Int64($0) }), bytes > 0 {
            parts.append(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let layout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Button(action: details) {
                HStack(spacing: 14) {
                    AsyncImage(url: URL(string: app.artworkUrl100)) { image in
                        image.resizable().scaledToFit()
                    } placeholder: { Image(systemName: "app").font(.title).foregroundStyle(.secondary) }
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(app.trackName).font(.body.weight(.medium)).lineLimit(2)
                        Text((rank.map { "\($0) · " } ?? "") + (app.primaryGenreName ?? app.artistName))
                            .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        if !facts.isEmpty {
                            Text(facts).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.accessibilityHint("Details").disabled(data.isDowngrading || data.storeRequestCount > 0)
            Button(action: download) {
                Text("Download").font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.75)
                    .padding(.horizontal, 16).frame(minWidth: 74, minHeight: 30)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    .frame(minHeight: 44).contentShape(Rectangle())
            }.accessibilityHint("Choose version").disabled(data.isDowngrading || data.storeRequestCount > 0)
            if data.isAuthenticated && app.price == 0 {
                let queued = data.queue.contains { $0.id == app.id } || (data.isDowngrading && data.activeDownloadName == app.trackName)
                Button {
                    data.queue.append(app)
                    data.advanceQueue()
                } label: {
                    Image(systemName: queued ? "checkmark.circle.fill" : "text.badge.plus")
                        .help("Queue latest version")
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }.disabled(queued || data.showStoreVersions)
                    .accessibilityLabel("Queue latest version")
            }
            if !size.isAccessibilitySize {
                Button(action: details) {
                    Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary)
                        .frame(minHeight: 44)
                }.accessibilityHidden(true).disabled(data.isDowngrading || data.storeRequestCount > 0)
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 4)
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
    private let categories = [(0, "All"), (6014, "Games"), (6017, "Education"), (6016, "Entertainment"), (6007, "Productivity"), (6002, "Utilities")]
    private var flag: String {
        data.catalogCountry.uppercased().unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value).map { String($0) } }.joined()
    }
    private var summary: String {
        let category = categories.first { $0.0 == genre }?.1 ?? "All"
        return [flag + " " + regionName(data.catalogCountry), tablet ? "iPadOS" : "iOS", category.localized].joined(separator: " · ")
    }
    var body: some View {
        List {
            Section {
                Group {
                    if typeSize.isAccessibilitySize || width == .compact { selector.pickerStyle(.menu) }
                    else { selector.pickerStyle(.segmented) }
                }.listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0)).listRowBackground(Color.clear)
            } footer: { Text(summary) }
            if loading {
                ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear)
            } else if rows.isEmpty {
                Section {
                    Text("Store lookup failed. Please try again.").foregroundStyle(.secondary)
                    Button("Try again") { retry += 1 }
                }
            } else {
                ForEach(rows) { item in
                    Section {
                        StoreCard(app: item.app, rank: item.rank, details: {
                            ArtworkIndex.save(item.app)
                            preview = item.app
                        }, download: {
                            ArtworkIndex.save(item.app)
                            open(item.app.trackViewUrl)
                        })
                    }
                }
            }
        }
        .glassCanvas()
        .navigationTitle(chart.title.localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { region = true } label: {
                    Text(verbatim: flag).font(.title3).frame(minWidth: 44, minHeight: 44)
                }.accessibilityLabel("Catalog region")
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Picker("App Store", selection: $tablet) {
                        Text(verbatim: "iOS").tag(false)
                        Text(verbatim: "iPadOS").tag(true)
                    }
                    Picker("Category", selection: $genre) {
                        ForEach(categories.indices, id: \.self) { i in Text(categories[i].1.localized).tag(categories[i].0) }
                    }
                } label: {
                    Image(systemName: genre == 0 ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                        .frame(minWidth: 44, minHeight: 44)
                }.accessibilityLabel("Category")
            }
        }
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

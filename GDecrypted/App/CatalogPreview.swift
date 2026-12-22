import SwiftUI

struct RecentSearches: View {
    let recent: [String]
    let search: (String) -> Void
    let clear: () -> Void

    var body: some View {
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
}

extension View {
    func catalogDestination(_ item: Binding<ITunesApp?>, choose: @escaping (ITunesApp) -> Void) -> some View {
        navigationDestination(isPresented: Binding(get: { item.wrappedValue != nil }, set: {
            if !$0 { item.wrappedValue = nil }
        })) {
            if let app = item.wrappedValue { CatalogPreview(item: app) { choose(app) } }
        }
    }
}

struct WatchList: View {
    @AppStorage("followedApps") private var saved = Data()
    @EnvironmentObject private var data: AppData
    @State private var preview: ITunesApp?
    @State private var changes: [Int: ITunesApp] = [:]
    private var items: [ITunesApp] { (try? JSONDecoder().decode([ITunesApp].self, from: saved)) ?? [] }

    var body: some View {
        List {
            if items.isEmpty { Text("No records").foregroundStyle(.secondary) }
            ForEach(items) { app in
                Button { preview = changes[app.id] ?? app } label: {
                    VStack(alignment: .leading) {
                        Text(app.trackName)
                        Text([app.version, app.formattedPrice].compactMap { $0 }.joined(separator: " · "))
                            .foregroundStyle(.secondary)
                        if let new = changes[app.id] {
                            Label([new.version, new.formattedPrice].compactMap { $0 }.joined(separator: " · "), systemImage: "bell.fill")
                        }
                    }
                }
            }.onDelete { offsets in
                var list = items
                list.remove(atOffsets: offsets)
                if let value = try? JSONEncoder().encode(list) { saved = value }
            }
        }.glassCanvas().navigationTitle("Follow")
        .catalogDestination($preview) { data.openAppSelection($0.trackViewUrl) }
        .task(id: saved) {
            changes = [:]
            for item in items {
                guard !Task.isCancelled else { return }
                let country = URL(string: item.trackViewUrl)?.pathComponents.dropFirst().first ?? data.catalogCountry
                if let next = try? await ITunesApp.lookup(item.id, country: country).first,
                   next.version != item.version || next.price != item.price { changes[item.id] = next }
            }
        }
    }
}

extension ITunesApp {
    static func lookup(_ id: Int, country: String, developer: Bool = false) async throws -> [ITunesApp] {
        guard let url = URL(string: "https://itunes.apple.com/lookup?id=\(id)&country=\(country)&entity=software&limit=30") else { throw URLError(.badURL) }
        let (bytes, _) = try await URLSession.shared.data(from: url)
        guard let root = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              let rows = root["results"] as? [[String: Any]] else { throw URLError(.cannotParseResponse) }
        return rows.compactMap { row in
            guard let raw = try? JSONSerialization.data(withJSONObject: row),
                  let app = try? JSONDecoder().decode(ITunesApp.self, from: raw),
                  developer ? app.artistId == id : app.id == id else { return nil }
            return app
        }
    }
}

private struct CatalogPreview: View {
    let item: ITunesApp
    let choose: () -> Void
    @EnvironmentObject private var data: AppData
    @AppStorage("followedApps") private var saved = Data()
    @AppStorage("catalog.tablet") private var tablet = false
    @State private var siblings: [ITunesApp] = []
    @State private var related: ITunesApp?
    @State private var reviews: [Review] = []
    @State private var expanded = false
    private var watched: [ITunesApp] { (try? JSONDecoder().decode([ITunesApp].self, from: saved)) ?? [] }
    private var followed: Bool { watched.contains { $0.id == item.id } }
    private var country: String { URL(string: item.trackViewUrl)?.pathComponents.dropFirst().first ?? data.catalogCountry }
    private var shots: [String] {
        let phone = item.screenshotUrls ?? []
        let pad = item.ipadScreenshotUrls ?? []
        return (tablet && !pad.isEmpty) || phone.isEmpty ? pad : phone
    }

    var body: some View {
        List {
            summary
            if !shots.isEmpty {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 10) {
                            ForEach(shots, id: \.self) { url in
                                AsyncImage(url: URL(string: url)) { image in
                                    image.resizable().scaledToFit()
                                } placeholder: { ProgressView().frame(height: 260) }
                                .frame(width: tablet ? 340 : 258).clipShape(RoundedRectangle(cornerRadius: 22))
                            }
                        }
                    }
                } header: { heading("Preview") }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }
            if let description = item.description, !description.isEmpty {
                Section {
                    Text(description).lineLimit(expanded ? nil : 4)
                    Button(expanded ? "Less".localized : "More".localized) { expanded.toggle() }
                }
            }
            Section {
                if let notes = item.releaseNotes, !notes.isEmpty {
                    DisclosureGroup("Release notes") { Text(notes).font(.subheadline) }
                }
                Button(action: choose) { Label("Choose version", systemImage: "clock.arrow.circlepath") }
            } header: { heading("Version history") }
            if !reviews.isEmpty {
                Section {
                    ForEach(reviews.prefix(3)) { review in review }
                    NavigationLink("All reviews") { List(reviews) { review in review }.glassCanvas().navigationTitle("Reviews") }
                } header: { heading("Reviews") }
            }
            Section {
                NavigationLink { PriceComparison(item: item) } label: { Label("Price comparison by region", systemImage: "globe") }
            } header: { heading("Price") }
            information
        }
        .glassCanvas().navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    var list = watched.filter { $0.id != item.id }
                    if !followed { list.append(item) }
                    if let value = try? JSONEncoder().encode(list) { saved = value }
                } label: { Label("Follow", systemImage: followed ? "bell.fill" : "bell") }
            }
        }
        .catalogDestination($related) { data.openAppSelection($0.trackViewUrl) }
        .task(id: item.id) {
            reviews = await Review.load(item.id, country)
            if let artist = item.artistId, !Task.isCancelled {
                siblings = (try? await ITunesApp.lookup(artist, country: country, developer: true))?.filter { $0.id != item.id } ?? []
            }
        }
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.title3.bold()).foregroundStyle(.primary).textCase(nil)
    }

    private var summary: some View {
        Section {
            HStack(spacing: 15) {
                AsyncImage(url: URL(string: item.artworkUrl100)) { image in image.resizable() } placeholder: { ProgressView() }
                    .frame(width: 112, height: 112).clipShape(RoundedRectangle(cornerRadius: 25))
                VStack(alignment: .leading, spacing: 7) {
                    Text(item.trackName).font(.title3.bold())
                    if let version = item.version { Text("v" + version).font(.caption).foregroundStyle(.secondary) }
                    Button(action: choose) {
                        Text("Download").font(.subheadline.bold()).padding(.horizontal, 16)
                            .frame(minWidth: 74, minHeight: 30).foregroundStyle(Color(uiColor: .systemBackground)).background(AppPalette.accent, in: Capsule())
                    }
                }
                Spacer(minLength: 0)
                if let url = URL(string: item.trackViewUrl) { ShareLink(item: url) { Image(systemName: "square.and.arrow.up") } }
            }.buttonStyle(.plain)
            HStack {
                VStack { Text("Platform"); Image(systemName: tablet ? "ipad" : "iphone"); Text(verbatim: tablet ? "iPadOS" : "iOS") }.frame(maxWidth: .infinity)
                Divider()
                VStack { Text("Catalog region"); Text(country.uppercased()).font(.title2.bold()) }.frame(maxWidth: .infinity)
            }.font(.caption).foregroundStyle(.secondary)
        }.listRowBackground(AppPalette.panel)
    }

    @ViewBuilder private var information: some View {
        Section {
            if let price = item.formattedPrice { LabeledContent("Price", value: item.price == 0 ? "Free".localized : price) }
            Button { UIPasteboard.general.string = String(item.id) } label: {
                HStack { Text("App ID"); Spacer(); Text(String(item.id)); Image(systemName: "doc.on.doc") }
            }
            if let bundle = item.bundleId { LabeledContent("Bundle ID", value: bundle).textSelection(.enabled) }
            if let bytes = item.fileSizeBytes.flatMap({ Int64($0) }) {
                LabeledContent("Size", value: ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
            }
            LabeledContent("Developer", value: item.artistName)
            if let url = URL(string: item.trackViewUrl) { Link("View in the App Store", destination: url) }
        } header: { heading("Information") }
        if !siblings.isEmpty {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 18) {
                        ForEach(siblings) { app in
                            Button { related = app } label: {
                                VStack {
                                    AsyncImage(url: URL(string: app.artworkUrl100)) { image in image.resizable() } placeholder: { ProgressView() }
                                        .frame(width: 76, height: 76).clipShape(RoundedRectangle(cornerRadius: 17))
                                    Text(app.trackName).font(.caption).lineLimit(1).frame(width: 78)
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                }
            } header: { heading("More by this developer") }
        }
    }
}

private struct Review: View, Identifiable {
    let id: String
    let rating: Int
    let title: String
    let content: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 3) {
                ForEach(1...5, id: \.self) { value in Image(systemName: value <= rating ? "star.fill" : "star") }
            }.font(.caption).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(content).font(.subheadline)
        }.padding(.vertical, 5)
    }
    static func load(_ id: Int, _ country: String) async -> [Review] {
        guard let url = URL(string: "https://itunes.apple.com/\(country)/rss/customerreviews/id=\(id)/sortby=mostrecent/json"),
              let (bytes, _) = try? await URLSession.shared.data(from: url),
              let root = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              let feed = root["feed"] as? [String: Any], let rows = feed["entry"] as? [[String: Any]] else { return [] }
        return rows.compactMap { row in
            func label(_ key: String) -> String? { (row[key] as? [String: Any])?["label"] as? String }
            guard let key = label("id"), let stars = Int(label("im:rating") ?? ""), let text = label("content") else { return nil }
            return Review(id: key, rating: stars, title: label("title") ?? "", content: text)
        }
    }
}

private struct PriceComparison: View {
    let item: ITunesApp
    @State private var prices: [String: String] = [:]
    @EnvironmentObject private var data: AppData
    @State private var loading = true
    var body: some View {
        List {
            if loading { ProgressView() }
            if !loading && prices.isEmpty { Text("No records") }
            ForEach(prices.keys.sorted(), id: \.self) { code in
                LabeledContent(Locale.current.localizedString(forRegionCode: code.uppercased()) ?? code, value: prices[code] ?? "")
            }
        }.glassCanvas().navigationTitle("Price comparison by region")
        .task {
            defer { loading = false }
            for code in Set([data.catalogCountry, data.accountCountry, "us", "tr", "gb", "de", "jp", "br", "in"]).sorted() {
                if Task.isCancelled { return }
                if let app = try? await ITunesApp.lookup(item.id, country: code).first {
                    prices[code] = app.price == 0 ? "Free".localized : app.formattedPrice
                }
            }
        }
    }
}

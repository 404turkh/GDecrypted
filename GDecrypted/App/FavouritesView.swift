import SwiftUI
import PartyUI

struct FavouritesView: View {
    var embedded = false
    @EnvironmentObject var appData: AppData
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                Section(header: HeaderLabel(text: "Favourites".localized, icon: "star.fill")) {
                    if appData.favourites.isEmpty {
                        LibraryPlaceholder(icon: "star.fill", title: "No Favourites Yet".localized,
                                           detail: "No Favourites Description".localized)
                            .listRowBackground(Color.clear)
                    } else {
                        ForEach(appData.favourites) { favourite in
                            Button {
                                Haptic.shared.play(.soft)
                                if embedded { appData.openAppSelection(favourite.appLink, country: favourite.catalogCountry ?? appData.accountCountry) }
                                else { appData.appLink = favourite.appLink; dismiss() }
                            } label: { FavouriteAppCell(favourite: favourite) }
                            .buttonStyle(GlassRowStyle())
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                let favourite = appData.favourites[index]
                                appData.favourites = FavouritesStore.remove(favourite)
                            }
                        }
                    }
                }
            }
            .glassCanvas()
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle("Favourites".localized)
            .toolbar {
                if !embedded { ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "xmark")
                    }
                } }
            }
        }
    }
}

struct FavouriteAppCell: View {
    let favourite: FavouriteApp
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                SymbolTile(name: "star.fill")
                VStack(alignment: .leading, spacing: 4) {
                    Text(favourite.appName)
                        .font(.headline)
                    Text(favourite.bundleId)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(favourite.dateAdded, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    FavouritesView()
        .environmentObject(AppData.shared)
}

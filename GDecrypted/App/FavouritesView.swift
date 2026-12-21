import UIKit
import SwiftUI

struct FavouritesView: View {
    var embedded = false
    @EnvironmentObject var appData: AppData
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    if appData.favourites.isEmpty {
                        LibraryPlaceholder(icon: "star.fill", title: "No Favourites Yet".localized,
                                           detail: "No Favourites Description".localized)
                            .listRowBackground(Color.clear)
                    } else {
                        ForEach(appData.favourites) { favourite in
                            Button {
                                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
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
            .navigationBarTitleDisplayMode(embedded ? .large : .inline)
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
            HStack(spacing: 14) {
                FavouriteArtwork(app: favourite, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(favourite.appName)
                        .font(.body.weight(.medium)).lineLimit(2)
                    Text(favourite.bundleId)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(favourite.dateAdded, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.medium))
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

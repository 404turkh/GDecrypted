// Created by nxtcoreee3 on 6/20/26.

import SwiftUI
import UniformTypeIdentifiers

@main
struct GDecryptedApp: App {
    @StateObject private var appData = AppData.shared
    @StateObject private var localizationManager = LocalizationManager.shared
    @StateObject private var sap = GDecryptedSAPSigner.shared
    
    @AppStorage("displayMode") private var displayMode = "dark"
    @AppStorage("autoCleanApp") var autoCleanApp: Bool = true
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .tint(AppPalette.accent)
                .preferredColorScheme(displayMode == "dark" ? .dark : (displayMode == "light" ? .light : nil))
                .overlay(alignment: .bottomTrailing) {
                    if sap.isPresented, let webView = sap.webView {
                        GDecryptedSAPWebView(webView: webView)
                            .frame(width: 4, height: 4)
                            .opacity(0.02)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .environmentObject(appData)
                .environment(\.locale, .init(identifier: localizationManager.currentLanguage.rawValue))
                .environment(\.layoutDirection, [Language.arabic, Language.persian].contains(localizationManager.currentLanguage) ? .rightToLeft : .leftToRight)
                .onAppear {
                    if autoCleanApp {
                        cleanUp()
                    }
                    // Warm up WebKit before the next login.
                    if !appData.isAuthenticated { sap.prewarm() }
                }
                .onOpenURL { schemedURL in
                    if ["device-result", "device-cancelled"].contains(schemedURL.host ?? "") {
                        // Ignore callbacks from versions that used an external helper.
                        return
                    }
                    let rawURL = schemedURL.absoluteString
                        .replacingOccurrences(of: "gdecrypted:", with: "")
                    if let appLink = rawURL.removingPercentEncoding {
                        appData.openAppSelection(appLink)
                        #if DEBUG
                        print("Successfully received app link! \(appLink)")
                        #endif
                    }
                }
        }
    }
}

extension String: @retroactive Error {}

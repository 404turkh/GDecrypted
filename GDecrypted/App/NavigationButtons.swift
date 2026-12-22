import UIKit
import SwiftUI
import MapleSAP

struct NavigationButtons: View {
    @EnvironmentObject var appData: AppData
    var body: some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            appData.startAppleLogin()
        }) {
            Group {
                if appData.isAuthenticating {
                    Label("Signing in…", systemImage: "hourglass")
                } else if appData.hasSent2FACode {
                    Label((appData.signInForm.isRetryingVerification ? "Retry verification" : "Verify code").localized, systemImage: "checkmark.shield.fill")
                } else {
                    Label("Sign in", systemImage: "key.fill")
                }
            }
            .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16).frame(minHeight: 48)
        .foregroundStyle(Color(uiColor: .systemBackground))
        .background(AppPalette.accent, in: RoundedRectangle(cornerRadius: 13))
        .opacity(appData.canSubmitAppleLogin && !appData.isAuthenticating ? 1 : 0.3)
        .disabled(!appData.canSubmitAppleLogin || appData.isAuthenticating)
    }
}

func extractAppId(from link: String) -> String {
    let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
    if let id = StoreParsing.identifier(trimmed) { return id }
    guard let url = URL(string: trimmed), url.scheme == "https",
          ["apps.apple.com", "itunes.apple.com"].contains(url.host?.lowercased() ?? "") else { return "" }
    return url.pathComponents.compactMap { $0.hasPrefix("id") ? StoreParsing.identifier(String($0.dropFirst(2))) : nil }.last ?? ""
}

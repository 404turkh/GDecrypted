import SwiftUI
import PartyUI
import MapleSAP

// Account owns sign-in; other actions live on their respective tabs.
struct NavigationButtons: View {
    @EnvironmentObject var appData: AppData
    var body: some View {
        Button(action: {
            Haptic.shared.play(.soft)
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
        .glassControl(prominent: true)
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

import UIKit

@MainActor
enum AppNotice {
    static func present(title: String, body: String) {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap { $0.windows }
        guard var presenter = windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
        while let next = presenter.presentedViewController {
            presenter = next
        }
        let alert = UIAlertController(title: title, message: body, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK".localized, style: .default))
        presenter.present(alert, animated: true)
    }
}

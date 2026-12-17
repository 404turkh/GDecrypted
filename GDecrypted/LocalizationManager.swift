import SwiftUI
import Combine

nonisolated enum Language: String, CaseIterable, Identifiable {
    case turkish = "tr"
    case english = "en"
    case spanish = "es"
    case french = "fr"
    case chinese = "zh"
    case swedish = "sv"
    case norwegian = "no"
    
    var id: String { self.rawValue }
    
    var displayName: String {
        switch self {
        case .turkish: return "Türkçe"
        case .english: return "English"
        case .spanish: return "Español"
        case .french: return "Français"
        case .chinese: return "中文"
        case .swedish: return "Svenska"
        case .norwegian: return "Norsk"
        }
    }
}

@MainActor
class LocalizationManager: ObservableObject {
    
    static let shared = LocalizationManager()
    
    @Published var currentLanguage: Language {
        didSet {
            UserDefaults.standard.set(currentLanguage.rawValue, forKey: "appLanguage")
        }
    }
    
    init() {
        currentLanguage = LanguagePreference.selected
    }

    nonisolated func localizedString(_ key: String) -> String { key.localized }
}

nonisolated enum LanguagePreference {
    static var selected: Language {
        if let code = UserDefaults.standard.string(forKey: "appLanguage"),
           let saved = Language(rawValue: code) { return saved }
        let first = Locale.preferredLanguages.first ?? "en"
        return Locale(identifier: first).language.languageCode?.identifier == "tr" ? .turkish : .english
    }
}

extension String {
    nonisolated var localized: String {
        let code = LanguagePreference.selected.rawValue
        guard let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return self }
        return bundle.localizedString(forKey: self, value: self, table: nil)
    }
}

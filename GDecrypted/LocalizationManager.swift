import SwiftUI
import Combine

nonisolated enum Language: String, CaseIterable, Identifiable {
    case english = "en"
    case turkish = "tr"
    case spanish = "es"
    case french = "fr"
    case chinese = "zh"
    case swedish = "sv"
    case norwegian = "no"
    case german = "de"
    case russian = "ru"
    case arabic = "ar"
    case brazilianPortuguese = "pt-BR"
    case italian = "it"
    case japanese = "ja"
    case korean = "ko"
    case indonesian = "id"
    case vietnamese = "vi"
    case ukrainian = "uk"
    case azerbaijani = "az"
    case persian = "fa"
    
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
        case .german: return "Deutsch"
        case .russian: return "Русский"
        case .arabic: return "العربية"
        case .brazilianPortuguese: return "Português (Brasil)"
        case .italian: return "Italiano"
        case .japanese: return "日本語"
        case .korean: return "한국어"
        case .indonesian: return "Bahasa Indonesia"
        case .vietnamese: return "Tiếng Việt"
        case .ukrainian: return "Українська"
        case .azerbaijani: return "Azərbaycanca"
        case .persian: return "فارسی"
        }
    }
}

@MainActor
class LocalizationManager: ObservableObject {
    
    static let shared = LocalizationManager()
    
    @Published var overrideLanguage: Language? = LanguagePreference.saved {
        didSet {
            if let language = overrideLanguage {
                UserDefaults.standard.set(language.rawValue, forKey: LanguagePreference.key)
            } else {
                UserDefaults.standard.removeObject(forKey: LanguagePreference.key)
            }
        }
    }

    var currentLanguage: Language { overrideLanguage ?? LanguagePreference.device }

    nonisolated func localizedString(_ key: String) -> String { key.localized }
}

nonisolated enum LanguagePreference {
    static let key = "appLanguage"

    static var saved: Language? {
        UserDefaults.standard.string(forKey: key).flatMap { Language(rawValue: $0) }
    }

    static func resolve(_ identifier: String) -> Language {
        let code = String(identifier.lowercased().prefix { $0 != "-" && $0 != "_" })
        switch code {
        case "pt": return .brazilianPortuguese
        case "nb", "nn": return .norwegian
        case "in": return .indonesian
        default: return Language(rawValue: code) ?? .english
        }
    }

    static var device: Language { resolve(Locale.preferredLanguages.first ?? "en") }
    static var selected: Language { saved ?? device }
}

extension String {
    nonisolated var localized: String {
        let code = LanguagePreference.selected.rawValue
        func lookup(_ language: String) -> String? {
            guard let path = Bundle.main.path(forResource: language, ofType: "lproj"),
                  let bundle = Bundle(path: path) else { return nil }
            let value = bundle.localizedString(forKey: self, value: "__missing_translation__", table: nil)
            return value == "__missing_translation__" || value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : value
        }
        return lookup(code) ?? lookup("en") ?? self
    }
}

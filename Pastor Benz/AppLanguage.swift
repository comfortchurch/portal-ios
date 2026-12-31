import Foundation

/// Tamil / English labels for native chrome. The portal stores the member's
/// language on the server; the app mirrors it after each page render.
enum AppLanguage: String {
    case english = "en"
    case tamil = "ta"

    private static let defaultsKey = "comfortchurch.appLanguage"

    static var current: AppLanguage {
        get {
            if let stored = UserDefaults.standard.string(forKey: defaultsKey),
               let language = AppLanguage(rawValue: stored) {
                return language
            }
            if Locale.current.language.languageCode?.identifier == "ta" {
                return .tamil
            }
            return .english
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
        }
    }

    static let didChangeNotification = Notification.Name("ComfortChurchAppLanguageDidChange")

    /// Persist a newly observed language and notify tab chrome if it changed.
    @discardableResult
    static func update(_ language: AppLanguage) -> Bool {
        guard language != current else { return false }
        current = language
        NotificationCenter.default.post(name: didChangeNotification, object: language)
        return true
    }
}

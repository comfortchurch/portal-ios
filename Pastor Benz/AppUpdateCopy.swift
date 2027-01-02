import Foundation

enum AppUpdateCopy {
    static var optionalTitle: String {
        AppLanguage.current == .tamil
            ? "Pastor Benz செயலியின் புதிய பதிப்பு கிடைக்கிறது"
            : "A new version of Pastor Benz is available"
    }

    static var update: String {
        AppLanguage.current == .tamil ? "புதுப்பிக்கவும்" : "Update"
    }

    static var later: String {
        AppLanguage.current == .tamil ? "பிறகு" : "Later"
    }

    static var forcedTitle: String {
        AppLanguage.current == .tamil
            ? "தொடர புதுப்பிக்கவும்"
            : "Please update to continue"
    }
}

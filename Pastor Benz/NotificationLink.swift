// NotificationLink.swift
import Foundation

/// Resolves the link in a push payload to a URL the app is willing to open,
/// and holds a tapped link until the navigator is ready to route it.
enum NotificationLink {
    /// Set by the notification delegate when a tap arrives. On a cold start
    /// this runs before SceneDelegate has created its window/navigator, so the
    /// link waits here until `takePending()` is called.
    private(set) static var pending: URL?

    static func setPending(_ url: URL) { pending = url }

    static func takePending() -> URL? {
        defer { pending = nil }
        return pending
    }

    /// Reads `url` (what the server sends, same as Android), falling back to the
    /// legacy `link` key. Accepts an absolute URL or a path like `/forum/?post=1`.
    /// Returns nil unless the result is on the app's own origin, so a payload
    /// can't make the app open an arbitrary site.
    static func url(from userInfo: [AnyHashable: Any], base: URL) -> URL? {
        for key in ["url", "link"] {
            guard let raw = userInfo[key] as? String,
                  !raw.trimmingCharacters(in: .whitespaces).isEmpty,
                  let resolved = URL(string: raw, relativeTo: base)?.absoluteURL,
                  isTrusted(resolved, base: base) else { continue }
            return resolved
        }
        return nil
    }

    private static func isTrusted(_ url: URL, base: URL) -> Bool {
        url.scheme?.lowercased() == base.scheme?.lowercased()
            && url.host?.lowercased() == base.host?.lowercased()
            && url.port == base.port
    }
}

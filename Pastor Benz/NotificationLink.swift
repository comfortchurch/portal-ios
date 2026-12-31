import Foundation

/// Resolves the link in a push payload to a URL the app is willing to open,
/// and holds a tapped link until the tab bar is ready to route it.
enum NotificationLink {
    /// Set by the notification delegate when a tap arrives. On a cold start
    /// this runs before SceneDelegate has created its window, so the link
    /// waits here until `takePending()` is called.
    private(set) static var pending: URL?
    private(set) static var pendingDeliveryID: String?

    static func setPending(_ url: URL) { pending = url }

    static func setPendingDeliveryID(_ deliveryID: String) {
        pendingDeliveryID = deliveryID
    }

    static func takePending() -> URL? {
        defer { pending = nil }
        return pending
    }

    static func takePendingDeliveryID() -> String? {
        defer { pendingDeliveryID = nil }
        return pendingDeliveryID
    }

    /// Reads `url` (what the server sends), falling back to the legacy `link`
    /// key. Accepts an absolute URL or a path like `/forum/?post=1`.
    /// Returns nil unless the result is on the app's own origin.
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

    static func deliveryID(from userInfo: [AnyHashable: Any]) -> String? {
        if let value = userInfo["delivery_id"] as? String {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let value = userInfo["delivery_id"] as? NSNumber {
            return value.stringValue
        }
        return nil
    }

    private static func isTrusted(_ url: URL, base: URL) -> Bool {
        url.scheme?.lowercased() == base.scheme?.lowercased()
            && url.host?.lowercased() == base.host?.lowercased()
            && url.port == base.port
    }
}

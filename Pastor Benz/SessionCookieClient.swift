import Foundation
import WebKit

/// POSTs JSON with the Hotwire Native WebView session cookies, matching
/// `/notifications/save-token/` authentication.
enum SessionCookieClient {
    @discardableResult
    static func postJSON(path: String, body: [String: Any], baseURL: URL) async -> Bool {
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL else { return false }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let cookies = await cookies(for: url)
        if !cookies.isEmpty {
            let headers = HTTPCookie.requestHeaderFields(with: cookies)
            for (field, value) in headers {
                request.setValue(value, forHTTPHeaderField: field)
            }
        }

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse {
                if (200...299).contains(http.statusCode) {
                    return true
                }
                print("⚠️ SessionCookieClient: \(path) returned \(http.statusCode)")
                return false
            }
            return false
        } catch {
            print("⚠️ SessionCookieClient: \(path) failed - \(error)")
            return false
        }
    }

    private static func cookies(for url: URL) async -> [HTTPCookie] {
        let webCookies = await withCheckedContinuation { continuation in
            WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
                continuation.resume(returning: cookies)
            }
        }

        let matchingWeb = webCookies.filter { cookieMatches($0, url: url) }
        if !matchingWeb.isEmpty {
            return matchingWeb
        }
        return HTTPCookieStorage.shared.cookies(for: url) ?? []
    }

    private static func cookieMatches(_ cookie: HTTPCookie, url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        let domain = cookie.domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return host == domain || host.hasSuffix(".\(domain)")
    }
}

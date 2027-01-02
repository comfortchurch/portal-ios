import WebKit

/// Home Sign In links sit inside `<turbo-frame id="main-content">`.
/// Turbo handles those taps inside the frame, so the Home root is replaced
/// and never gets a native push. Promote login links to the top frame so
/// Hotwire Native opens Login as its own screen with a back button.
enum LoginLinkPromotion {
    static let script = WKUserScript(
        source: source,
        injectionTime: .atDocumentStart,
        forMainFrameOnly: false
    )

    static func install(on webView: WKWebView) {
        webView.evaluateJavaScript(source, completionHandler: nil)
    }

    private static let source = """
    (function() {
      if (window.__comfortPromoteLoginLinks) { return; }
      window.__comfortPromoteLoginLinks = true;

      function isLoginLink(anchor) {
        if (!anchor || !anchor.href) { return false; }
        try {
          var url = new URL(anchor.href, location.href);
          var path = url.pathname.replace(/\\/+$/, '') || '/';
          return path === '/accounts/login';
        } catch (e) {
          return false;
        }
      }

      function promote(anchor) {
        if (isLoginLink(anchor)) {
          anchor.setAttribute('data-turbo-frame', '_top');
        }
      }

      function promoteAll(root) {
        var scope = root && root.querySelectorAll ? root : document;
        scope.querySelectorAll('a[href]').forEach(promote);
      }

      document.addEventListener('click', function(event) {
        var anchor = event.target && event.target.closest ? event.target.closest('a[href]') : null;
        promote(anchor);
      }, true);

      document.addEventListener('DOMContentLoaded', function() { promoteAll(document); });
      document.addEventListener('turbo:load', function() { promoteAll(document); });
      document.addEventListener('turbo:frame-load', function(event) { promoteAll(event.target); });
      promoteAll(document);
    })();
    """
}

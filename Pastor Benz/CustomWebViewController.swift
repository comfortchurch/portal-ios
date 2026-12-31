import HotwireNative
import UIKit
import WebKit

class CustomWebViewController: HotwireWebViewController {
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func visitableDidRender() {
        super.visitableDidRender()
        detectLanguage()
    }

    private func detectLanguage() {
        visitableView.webView?.evaluateJavaScript(
            """
            (function() {
              var tamil = document.querySelector('#language-ta');
              if (tamil && tamil.checked) { return 'ta'; }
              var english = document.querySelector('#language-en');
              if (english && english.checked) { return 'en'; }
              return '';
            })();
            """
        ) { result, _ in
            guard let raw = result as? String, let language = AppLanguage(rawValue: raw) else {
                return
            }
            AppLanguage.update(language)
        }
    }
}

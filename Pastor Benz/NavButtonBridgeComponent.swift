import Foundation
import HotwireNative
import Kingfisher
import UIKit

/// Renders the portal's `nav-button` payload as trailing navigation-bar items.
final class NavButtonBridgeComponent: BridgeComponent {
    override class var name: String { "nav-button" }

    private var cachedButtons: [NavButton] = []
    private var barItemsByID: [String: UIBarButtonItem] = [:]

    private var viewController: UIViewController? {
        delegate?.destination as? UIViewController
    }

    override func onReceive(message: Message) {
        guard message.event == "connect" else { return }
        guard let payload: ConnectPayload = message.data() else {
            print("⚠️ NavButtonBridgeComponent: failed to decode connect payload")
            restoreButtonsFromPageIfNeeded()
            return
        }
        cachedButtons = payload.buttons
        renderCachedButtons()
    }

    override func onViewWillAppear() {
        reapplyButtons()
    }

    override func onViewDidAppear() {
        reapplyButtons()
        restoreButtonsFromPageIfNeeded()
    }

    /// Re-apply the last payload. Connect can arrive before the controller is
    /// on screen, and a later visit must not depend on pull-to-refresh.
    func reapplyButtons() {
        guard !cachedButtons.isEmpty else { return }
        renderCachedButtons()
    }

    /// If the bridge connect was ignored because the destination was not
    /// active yet, read the same payload from the page.
    func restoreButtonsFromPageIfNeeded() {
        guard cachedButtons.isEmpty else {
            renderCachedButtons()
            return
        }

        delegate?.webView?.evaluateJavaScript(
            """
            (function() {
              var el = document.querySelector('[data-controller="nav-button"]');
              return el ? (el.getAttribute('data-bridge-buttons') || '') : '';
            })();
            """
        ) { [weak self] result, _ in
            guard
                let raw = result as? String,
                let data = raw.data(using: .utf8),
                let buttons = try? JSONDecoder().decode([NavButton].self, from: data),
                !buttons.isEmpty
            else {
                return
            }
            self?.cachedButtons = buttons
            self?.renderCachedButtons()
        }
    }

    private func renderCachedButtons() {
        guard let viewController else { return }

        barItemsByID.removeAll()
        // `rightBarButtonItems` lays out trailing-to-leading, so reverse the
        // web order (language, notifications, profile) to keep that sequence.
        let items = cachedButtons.reversed().map { button in
            makeItem(for: button)
        }
        viewController.navigationItem.rightBarButtonItems = items
    }

    private func makeItem(for button: NavButton) -> UIBarButtonItem {
        if #available(iOS 26.0, *) {
            return makeSystemItem(for: button)
        }
        return makeFallbackItem(for: button)
    }

    @available(iOS 26.0, *)
    private func makeSystemItem(for button: NavButton) -> UIBarButtonItem {
        let item = UIBarButtonItem(
            image: UIImage(systemName: symbolName(for: button)),
            primaryAction: UIAction { [weak self] _ in
                self?.replyTap(id: button.id)
            }
        )
        item.accessibilityLabel = button.title
        item.badge = badge(for: button.badge)
        barItemsByID[button.id] = item

        if let imageURL = button.imageURL, let url = URL(string: imageURL) {
            loadAvatar(url, buttonID: button.id, scale: viewController?.traitCollection.displayScale ?? 3)
        }
        return item
    }

    private func makeFallbackItem(for button: NavButton) -> UIBarButtonItem {
        let itemButton = BadgedButton(type: .system)
        itemButton.accessibilityLabel = button.title
        itemButton.tintColor = Theme.tint
        itemButton.badgeValue = visibleBadgeCount(button.badge)
        itemButton.addAction(UIAction { [weak self] _ in
            self?.replyTap(id: button.id)
        }, for: .touchUpInside)

        if let imageURL = button.imageURL, let url = URL(string: imageURL) {
            itemButton.setSymbol(symbolName(for: button))
            loadAvatar(url, onto: itemButton)
        } else {
            itemButton.setSymbol(symbolName(for: button))
        }

        let item = UIBarButtonItem(customView: itemButton)
        item.accessibilityLabel = button.title
        return item
    }

    /// The server sends `bell.badge` when unread > 0. That symbol already
    /// draws a badge circle; combined with a custom overlay it becomes a
    /// blank white dot on Liquid Glass. Use the plain symbol and a real count.
    private func symbolName(for button: NavButton) -> String {
        let raw = button.iosImage ?? "circle"
        if raw == "bell.badge" || raw.hasPrefix("bell.badge") {
            return "bell"
        }
        return raw
    }

    @available(iOS 26.0, *)
    private func badge(for count: Int?) -> UIBarButtonItem.Badge? {
        guard let count = visibleBadgeCount(count) else { return nil }
        var badge = UIBarButtonItem.Badge.count(count)
        badge.backgroundColor = .systemRed
        badge.foregroundColor = .white
        return badge
    }

    private func visibleBadgeCount(_ count: Int?) -> Int? {
        guard let count, count > 0 else { return nil }
        return count
    }

    private func loadAvatar(_ url: URL, buttonID: String, scale: CGFloat) {
        loadAvatarImage(url, scale: scale) { [weak self] image in
            self?.barItemsByID[buttonID]?.image = image.withRenderingMode(.alwaysOriginal)
        }
    }

    private func loadAvatar(_ url: URL, onto button: BadgedButton) {
        loadAvatarImage(url, scale: button.traitCollection.displayScale) { image in
            button.setAvatar(image)
        }
    }

    private func loadAvatarImage(_ url: URL, scale: CGFloat, completion: @escaping (UIImage) -> Void) {
        let size = CGSize(width: 28, height: 28)
        let processor = DownsamplingImageProcessor(size: size)
            |> RoundCornerImageProcessor(cornerRadius: 14)
        KingfisherManager.shared.retrieveImage(
            with: url,
            options: [
                .processor(processor),
                .scaleFactor(scale),
                .cacheOriginalImage
            ]
        ) { result in
            guard case .success(let value) = result else { return }
            DispatchQueue.main.async {
                completion(value.image)
            }
        }
    }

    private func replyTap(id: String) {
        Task {
            do {
                try await reply(to: "connect", with: TapReply(id: id))
            } catch {
                print("⚠️ NavButtonBridgeComponent: reply error - \(error)")
            }
        }
    }
}

private extension NavButtonBridgeComponent {
    struct ConnectPayload: Decodable {
        let buttons: [NavButton]
    }

    struct NavButton: Decodable {
        let id: String
        let title: String
        let iosImage: String?
        let url: String?
        let badge: Int?
        let imageURL: String?

        enum CodingKeys: String, CodingKey {
            case id, title, url, badge
            case iosImage = "ios_image"
            case imageURL = "image_url"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            title = try container.decodeIfPresent(String.self, forKey: .title) ?? id
            iosImage = try container.decodeIfPresent(String.self, forKey: .iosImage)
            url = try container.decodeIfPresent(String.self, forKey: .url)
            imageURL = try container.decodeIfPresent(String.self, forKey: .imageURL)

            if let intBadge = try? container.decodeIfPresent(Int.self, forKey: .badge) {
                badge = intBadge
            } else if let stringBadge = try? container.decodeIfPresent(String.self, forKey: .badge) {
                badge = Int(stringBadge)
            } else {
                badge = nil
            }
        }
    }

    struct TapReply: Encodable {
        let id: String
    }
}

/// Compact bar-button control that can show a numeric badge on iOS 18.
private final class BadgedButton: UIButton {
    private let badgeLabel = UILabel()

    var badgeValue: Int? {
        didSet { updateBadge() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    func setSymbol(_ name: String) {
        let image = UIImage(systemName: name) ?? UIImage(systemName: "circle")
        setImage(image, for: .normal)
        imageView?.contentMode = .scaleAspectFit
    }

    func setAvatar(_ image: UIImage) {
        setImage(image.withRenderingMode(.alwaysOriginal), for: .normal)
        imageView?.contentMode = .scaleAspectFill
        imageView?.layer.cornerRadius = 14
        imageView?.clipsToBounds = true
    }

    private func configure() {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 32),
            heightAnchor.constraint(equalToConstant: 32)
        ])

        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.backgroundColor = .systemRed
        badgeLabel.textColor = .white
        badgeLabel.font = .systemFont(ofSize: 10, weight: .semibold)
        badgeLabel.textAlignment = .center
        badgeLabel.layer.cornerRadius = 8
        badgeLabel.clipsToBounds = true
        badgeLabel.isHidden = true
        addSubview(badgeLabel)

        NSLayoutConstraint.activate([
            badgeLabel.topAnchor.constraint(equalTo: topAnchor, constant: -2),
            badgeLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 4),
            badgeLabel.heightAnchor.constraint(equalToConstant: 16),
            badgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 16)
        ])
    }

    private func updateBadge() {
        guard let badgeValue, badgeValue > 0 else {
            badgeLabel.isHidden = true
            badgeLabel.text = nil
            return
        }
        badgeLabel.isHidden = false
        badgeLabel.text = badgeValue > 99 ? "99+" : "\(badgeValue)"
    }
}

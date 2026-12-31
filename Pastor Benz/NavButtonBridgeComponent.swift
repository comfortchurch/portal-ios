import Foundation
import HotwireNative
import Kingfisher
import UIKit

/// Renders the portal's `nav-button` payload as trailing navigation-bar items.
final class NavButtonBridgeComponent: BridgeComponent {
    override class var name: String { "nav-button" }

    private var viewController: UIViewController? {
        delegate?.destination as? UIViewController
    }

    override func onReceive(message: Message) {
        guard message.event == "connect" else { return }
        guard let payload: ConnectPayload = message.data() else {
            print("⚠️ NavButtonBridgeComponent: failed to decode connect payload")
            return
        }
        render(buttons: payload.buttons)
    }

    override func onViewWillDisappear() {
        viewController?.navigationItem.rightBarButtonItems = nil
    }

    private func render(buttons: [NavButton]) {
        guard let viewController else { return }

        // `rightBarButtonItems` lays out trailing-to-leading, so reverse the
        // web order (language, notifications, profile) to keep that sequence.
        let items = buttons.reversed().map { button in
            makeItem(for: button)
        }
        viewController.navigationItem.rightBarButtonItems = items
    }

    private func makeItem(for button: NavButton) -> UIBarButtonItem {
        let itemButton = BadgedButton(type: .system)
        itemButton.accessibilityLabel = button.title
        itemButton.tintColor = .label
        itemButton.badgeValue = button.badge
        itemButton.addAction(UIAction { [weak self] _ in
            self?.replyTap(id: button.id)
        }, for: .touchUpInside)

        if let imageURL = button.imageURL, let url = URL(string: imageURL) {
            itemButton.setSymbol(button.iosImage ?? "person.crop.circle")
            loadAvatar(url, onto: itemButton)
        } else {
            itemButton.setSymbol(button.iosImage ?? "circle")
        }

        let item = UIBarButtonItem(customView: itemButton)
        item.accessibilityLabel = button.title
        return item
    }

    private func loadAvatar(_ url: URL, onto button: BadgedButton) {
        let size = CGSize(width: 28, height: 28)
        let processor = DownsamplingImageProcessor(size: size)
            |> RoundCornerImageProcessor(cornerRadius: 14)
        KingfisherManager.shared.retrieveImage(
            with: url,
            options: [
                .processor(processor),
                .scaleFactor(itemButton.traitCollection.displayScale),
                .cacheOriginalImage
            ]
        ) { result in
            guard case .success(let value) = result else { return }
            DispatchQueue.main.async {
                button.setAvatar(value.image)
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

/// Compact bar-button control that can show a numeric badge.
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
            return
        }
        badgeLabel.isHidden = false
        badgeLabel.text = badgeValue > 99 ? "99+" : "\(badgeValue)"
    }
}

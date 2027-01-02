import UIKit

final class ForcedUpdateViewController: UIViewController {
    var storeURL: URL?
    var onUpdate: ((URL?) -> Void)?

    private let titleLabel = UILabel()
    private let updateButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        isModalInPresentation = true
        view.backgroundColor = Theme.background
        configureLayout()
        applyCopy()
    }

    func applyCopy() {
        titleLabel.text = AppUpdateCopy.forcedTitle
        var configuration = updateButton.configuration ?? .filled()
        configuration.title = AppUpdateCopy.update
        configuration.baseBackgroundColor = Theme.primaryContainer
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .medium
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 28, bottom: 14, trailing: 28)
        updateButton.configuration = configuration
    }

    private func configureLayout() {
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .preferredFont(forTextStyle: .title2)
        titleLabel.textColor = Theme.primary
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.adjustsFontForContentSizeCategory = true

        updateButton.translatesAutoresizingMaskIntoConstraints = false
        updateButton.addTarget(self, action: #selector(updateTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [titleLabel, updateButton])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 24
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            updateButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
        ])
    }

    @objc private func updateTapped() {
        onUpdate?(storeURL)
    }
}

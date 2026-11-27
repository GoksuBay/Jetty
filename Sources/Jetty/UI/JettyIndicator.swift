//
//  JettyIndicator.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI
import UIKit

final class JettyIndicator {
    private var window: JettyPassThroughWindow?

    var isVisible: Bool {
        guard let window else { return false }
        return !window.isHidden && window.windowScene != nil
    }

    // MARK: - Initialization
    init(scene: UIWindowScene) {
        let window = JettyPassThroughWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.backgroundColor = .clear
        window.isOpaque = false
        window.rootViewController = JettyIndicatorViewController()
        self.window = window
    }

    func show() {
        window?.isHidden = false
    }

    func hide() {
        window?.isHidden = true
        window?.rootViewController = nil
        window = nil
    }
}

/// Full-screen window that only accepts touches on the floating control.

final class JettyPassThroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit == rootViewController?.view ? nil : hit
    }
}

private enum JettyIndicatorPosition {
    private static let xKey = "jetty.indicator.x"
    private static let yKey = "jetty.indicator.y"

    static func save(x: CGFloat, y: CGFloat) {
        UserDefaults.standard.set(Double(x), forKey: xKey)
        UserDefaults.standard.set(Double(y), forKey: yKey)
    }

    static func load() -> CGPoint? {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: xKey) != nil, defaults.object(forKey: yKey) != nil else {
            return nil
        }
        return CGPoint(x: defaults.double(forKey: xKey), y: defaults.double(forKey: yKey))
    }
}

private final class JettyIndicatorViewController: UIViewController {
    private let iconButton = UIButton(type: .system)
    private var leadingConstraint: NSLayoutConstraint?
    private var topConstraint: NSLayoutConstraint?
    private var lastBounds: CGRect = .zero

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        configureButton()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        iconButton.layer.cornerRadius = iconButton.bounds.height / 2
        guard view.bounds != lastBounds, iconButton.bounds.width > 0 else { return }
        let firstLayout = lastBounds == .zero
        lastBounds = view.bounds
        if firstLayout {
            if let saved = JettyIndicatorPosition.load() {
                leadingConstraint?.constant = saved.x
                topConstraint?.constant = saved.y
            } else {
                leadingConstraint?.constant = view.bounds.width - view.safeAreaInsets.right - iconButton.bounds.width - 12
                let usableHeight = view.bounds.height - view.safeAreaInsets.top - view.safeAreaInsets.bottom
                topConstraint?.constant = view.safeAreaInsets.top + usableHeight * 0.35
            }
        }
        clampPosition()
        snapToNearestSide(animated: false)
    }

    // MARK: - Private
    private func configureButton() {
        iconButton.translatesAutoresizingMaskIntoConstraints = false
        iconButton.backgroundColor = UIColor(white: 0.12, alpha: 0.94)
        iconButton.overrideUserInterfaceStyle = .dark
        iconButton.tintColor = .white
        let symbol = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        iconButton.setImage(UIImage(systemName: JettyImages.Common.network, withConfiguration: symbol), for: .normal)
        iconButton.layer.borderWidth = 1
        iconButton.layer.borderColor = UIColor.white.withAlphaComponent(0.28).cgColor
        iconButton.accessibilityLabel = JettyStrings.Common.jetty
        iconButton.layer.cornerCurve = .continuous
        iconButton.layer.shadowColor = UIColor.black.cgColor
        iconButton.layer.shadowOpacity = 0.28
        iconButton.layer.shadowRadius = 8
        iconButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        iconButton.addTarget(self, action: #selector(openList), for: .touchUpInside)
        iconButton.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:))))
        view.addSubview(iconButton)

        let leading = iconButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12)
        let top = iconButton.topAnchor.constraint(equalTo: view.topAnchor, constant: 120)
        leadingConstraint = leading
        topConstraint = top

        NSLayoutConstraint.activate([
            leading,
            top,
            iconButton.widthAnchor.constraint(equalToConstant: 44),
            iconButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    private func clampPosition() {
        guard let leadingConstraint, let topConstraint else { return }
        let size = iconButton.bounds.size
        guard size.width > 0, size.height > 0 else { return }
        let insets = view.safeAreaInsets
        let minX = insets.left + 8
        let minY = insets.top + 8
        let maxX = max(minX, view.bounds.width - insets.right - size.width - 8)
        let maxY = max(minY, view.bounds.height - insets.bottom - size.height - 8)
        leadingConstraint.constant = min(max(leadingConstraint.constant, minX), maxX)
        topConstraint.constant = min(max(topConstraint.constant, minY), maxY)
    }

    /// Horizontal rest position is the nearer side. The vertical position stays where it was released.

    private func snapToNearestSide(animated: Bool) {
        guard let leadingConstraint, let topConstraint else { return }
        let width = iconButton.bounds.width
        guard width > 0 else { return }
        let insets = view.safeAreaInsets
        let minX = insets.left + 8
        let maxX = max(minX, view.bounds.width - insets.right - width - 8)
        let centerX = leadingConstraint.constant + width / 2
        leadingConstraint.constant = centerX < view.bounds.midX ? minX : maxX
        let apply = { self.view.layoutIfNeeded() }
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .allowUserInteraction], animations: apply)
        } else {
            apply()
        }
        JettyIndicatorPosition.save(x: leadingConstraint.constant, y: topConstraint.constant)
    }

    @objc private func openList() {
        JettyPresenter.open()
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let leadingConstraint, let topConstraint else { return }
        let translation = gesture.translation(in: view)
        leadingConstraint.constant += translation.x
        topConstraint.constant += translation.y
        gesture.setTranslation(.zero, in: view)
        clampPosition()
        if gesture.state == .ended || gesture.state == .cancelled {
            snapToNearestSide(animated: true)
        }
    }
}

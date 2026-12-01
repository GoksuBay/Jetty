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
    private static let xKey = JettyDefaultsKey.indicatorX.rawValue
    private static let yKey = JettyDefaultsKey.indicatorY.rawValue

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

private enum JettyIndicatorMetrics {
    static let size: CGFloat = 44
    /// Space kept between the control and the safe area.
    static let margin: CGFloat = 8
    static let initialTrailing: CGFloat = 12
    /// First position, as a fraction of the usable height.
    static let initialHeightRatio: CGFloat = 0.35
    static let snapDuration: TimeInterval = 0.22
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
                leadingConstraint?.constant = view.bounds.width - view.safeAreaInsets.right
                    - iconButton.bounds.width - JettyIndicatorMetrics.initialTrailing
                let usableHeight = view.bounds.height - view.safeAreaInsets.top - view.safeAreaInsets.bottom
                topConstraint?.constant = view.safeAreaInsets.top + usableHeight * JettyIndicatorMetrics.initialHeightRatio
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
            iconButton.widthAnchor.constraint(equalToConstant: JettyIndicatorMetrics.size),
            iconButton.heightAnchor.constraint(equalToConstant: JettyIndicatorMetrics.size)
        ])
    }

    private func clampPosition() {
        guard let leadingConstraint, let topConstraint else { return }
        let size = iconButton.bounds.size
        guard size.width > 0, size.height > 0 else { return }
        leadingConstraint.constant = leadingConstraint.constant.clamped(to: horizontalRange(for: size.width))
        topConstraint.constant = topConstraint.constant.clamped(to: verticalRange(for: size.height))
    }

    /// Horizontal rest position is the nearer side. The vertical position stays where it was released.
    private func snapToNearestSide(animated: Bool) {
        guard let leadingConstraint, let topConstraint else { return }
        let width = iconButton.bounds.width
        guard width > 0 else { return }
        let range = horizontalRange(for: width)
        let centerX = leadingConstraint.constant + width / 2
        leadingConstraint.constant = centerX < view.bounds.midX ? range.lowerBound : range.upperBound
        let apply = { self.view.layoutIfNeeded() }
        if animated {
            UIView.animate(
                withDuration: JettyIndicatorMetrics.snapDuration,
                delay: 0,
                options: [.curveEaseOut, .allowUserInteraction],
                animations: apply
            )
        } else {
            apply()
        }
        JettyIndicatorPosition.save(x: leadingConstraint.constant, y: topConstraint.constant)
    }

    private func horizontalRange(for width: CGFloat) -> ClosedRange<CGFloat> {
        let margin = JettyIndicatorMetrics.margin
        let minX = view.safeAreaInsets.left + margin
        return minX ... max(minX, view.bounds.width - view.safeAreaInsets.right - width - margin)
    }

    private func verticalRange(for height: CGFloat) -> ClosedRange<CGFloat> {
        let margin = JettyIndicatorMetrics.margin
        let minY = view.safeAreaInsets.top + margin
        return minY ... max(minY, view.bounds.height - view.safeAreaInsets.bottom - height - margin)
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

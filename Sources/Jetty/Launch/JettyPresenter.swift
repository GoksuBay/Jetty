//
//  JettyPresenter.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI
import UIKit

final class JettyHostController: UIHostingController<JettyInspectorView> {
    var onLeave: (() -> Void)?

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard presentingViewController == nil else { return }
        onLeave?()
    }
}

enum JettyPresenter {
    private static var host: JettyHostController?
    private static var pendingOpen = false

    static func open() {
        DispatchQueue.main.async {
            guard JettyRuntime.shared.isRunning else { return }
            let host = retainedHost()
            if host.presentingViewController != nil || host.isBeingPresented {
                return
            }
            if host.isBeingDismissed {
                pendingOpen = true
                return
            }
            guard let presenter = topPresenter(), !containsJetty(presenter) else { return }
            presenter.present(host, animated: true)
        }
    }

    /// Drops the remembered screen. The next open starts from the list.
    static func reset() {
        DispatchQueue.main.async {
            pendingOpen = false
            guard let host else { return }
            host.onLeave = nil
            self.host = nil
            if host.presentingViewController != nil {
                host.dismiss(animated: false)
            }
        }
    }

    // MARK: - Private
    private static func retainedHost() -> JettyHostController {
        if let host { return host }
        let host = JettyHostController(rootView: JettyInspectorView())
        host.modalPresentationStyle = .fullScreen
        host.onLeave = {
            DispatchQueue.main.async {
                guard pendingOpen else { return }
                pendingOpen = false
                open()
            }
        }
        self.host = host
        return host
    }

    private static func topPresenter() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return nil
        }
        let window = scene.windows.first(where: { $0 is JettyPassThroughWindow && !$0.isHidden })
            ?? scene.windows.first(where: { $0.isKeyWindow && !$0.isHidden })
            ?? scene.windows.first(where: { !$0.isHidden })
        guard let root = window?.rootViewController else { return nil }
        return top(of: root)
    }

    private static func top(of controller: UIViewController) -> UIViewController {
        if let presented = controller.presentedViewController, !presented.isBeingDismissed {
            return top(of: presented)
        }
        if let navigation = controller as? UINavigationController, let visible = navigation.visibleViewController {
            return top(of: visible)
        }
        if let tabs = controller as? UITabBarController, let selected = tabs.selectedViewController {
            return top(of: selected)
        }
        return controller
    }

    private static func containsJetty(_ controller: UIViewController) -> Bool {
        if controller is JettyHostController { return true }
        if let presented = controller.presentedViewController, containsJetty(presented) { return true }
        return false
    }
}

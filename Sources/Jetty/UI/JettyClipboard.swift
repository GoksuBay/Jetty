//
//  JettyClipboard.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import UIKit

enum JettyClipboard {
    static func copy(_ text: String) {
        UIPasteboard.general.string = text
    }
}

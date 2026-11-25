// swift-tools-version: 5.9
//
//  Package.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import PackageDescription

let package = Package(
    name: "Jetty",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(name: "Jetty", targets: ["Jetty"])
    ],
    targets: [
        .target(name: "Jetty"),
        .testTarget(name: "JettyTests", dependencies: ["Jetty"])
    ]
)

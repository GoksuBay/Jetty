//
//  JettyUnitTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Testing

/// One suite so tests that share routes, the gate, and modifiers do not run together.
@Suite(.serialized)

struct JettyUnitTests {}

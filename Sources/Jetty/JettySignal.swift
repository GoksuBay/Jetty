//
//  JettySignal.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation

/// One-way event with no payload. Subscribers are called on the main queue.

final class JettySignal: Publisher {
    typealias Output = Void
    typealias Failure = Never

    private let subject = PassthroughSubject<Void, Never>()

    func send() {
        subject.send(())
    }

    func receive<S: Subscriber>(subscriber: S) where S.Input == Void, S.Failure == Never {
        subject.receive(on: DispatchQueue.main).receive(subscriber: subscriber)
    }
}

//
//  JettyLiveTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Live {
        @Test
        func percentNeedsAKnownSize() {
            // Arrange
            let record = JettyTestSupport.record(url: "https://example.com/a")
            let unknown = JettyLiveCall(id: UUID(), record: record, received: 20, expected: nil)
            let empty = JettyLiveCall(id: UUID(), record: record, received: 0, expected: 0)

            // Act
            let unknownPercent = unknown.percent
            let unknownStatus = unknown.statusText
            let emptyPercent = empty.percent

            // Assert
            #expect(unknownPercent == nil)
            #expect(unknownStatus == "Sending")
            #expect(emptyPercent == nil)
        }

        @Test
        func percentUsesReceivedBytes() {
            // Arrange
            var call = JettyLiveCall(
                id: UUID(),
                record: JettyTestSupport.record(url: "https://example.com/file"),
                received: 0,
                expected: 100
            )

            // Act
            let start = call.percent
            let startStatus = call.statusText
            call.received = 42
            let middle = call.percent
            let middleStatus = call.statusText
            call.received = 250
            let capped = call.percent

            // Assert
            #expect(start == 0)
            #expect(startStatus == "Sending 0%")
            #expect(middle == 42)
            #expect(middleStatus == "Sending 42%")
            #expect(capped == 100)
        }

        @Test
        func percentRoundsDown() {
            // Arrange
            let call = JettyLiveCall(
                id: UUID(),
                record: JettyTestSupport.record(url: "https://example.com/file"),
                received: 199,
                expected: 1_000
            )

            // Act
            let percent = call.percent

            // Assert
            #expect(percent == 19)
        }

        @Test
        func zeroBytesDoNotChangeProgress() {
            // Arrange
            let live = JettyLive()
            let record = JettyTestSupport.record(url: "https://example.com/file")
            live.begin(JettyLiveCall(id: record.id, record: record, received: 10, expected: nil))
            live.setExpected(id: record.id, bytes: 100)

            // Act
            live.addReceived(id: record.id, byteCount: 0)
            live.setExpected(id: record.id, bytes: 0)
            let call = live.current().first

            // Assert
            #expect(call?.received == 10)
            #expect(call?.expected == 100)
            #expect(call?.percent == 10)
        }

        @Test
        func newestLiveCallIsFirst() {
            // Arrange
            let live = JettyLive()
            let first = JettyTestSupport.record(url: "https://example.com/a")
            let second = JettyTestSupport.record(url: "https://example.com/b")
            live.begin(JettyLiveCall(id: first.id, record: first, received: 0, expected: nil))

            // Act
            live.begin(JettyLiveCall(id: second.id, record: second, received: 0, expected: nil))

            // Assert
            #expect(live.current().map(\.id) == [second.id, first.id])
        }

        @Test
        func registryDropsTheCallWhenItEnds() {
            // Arrange
            let live = JettyLive()
            let record = JettyTestSupport.record(url: "https://example.com/file")
            live.begin(JettyLiveCall(id: record.id, record: record, received: 0, expected: nil))
            live.setExpected(id: record.id, bytes: 200)
            live.addReceived(id: record.id, byteCount: 50)

            // Act
            let percent = live.current().first?.percent
            live.end(id: record.id)
            let afterEnd = live.current()
            live.addReceived(id: record.id, byteCount: 10)

            // Assert
            #expect(percent == 25)
            #expect(afterEnd.isEmpty)
            #expect(live.current().isEmpty)
        }

        @Test
        func samePercentDoesNotPublishAgain() async {
            // Arrange
            let live = JettyLive()
            let record = JettyTestSupport.record(url: "https://example.com/file")

            // Act
            await confirmation(expectedCount: 2) { confirm in
                let subscription = live.changes.sink { _ in
                    confirm()
                }
                live.begin(JettyLiveCall(id: record.id, record: record, received: 0, expected: nil))
                live.setExpected(id: record.id, bytes: 1_000)
                live.addReceived(id: record.id, byteCount: 1)
                try? await Task.sleep(for: .milliseconds(300))
                withExtendedLifetime(subscription) {}
            }

            // Assert
            #expect(live.current().first?.percent == 0)
        }

        @Test
        func endingWithoutPublishDoesNotNotify() async {
            // Arrange
            let live = JettyLive()
            let record = JettyTestSupport.record(url: "https://example.com/file")

            // Act
            await confirmation(expectedCount: 1) { confirm in
                let subscription = live.changes.sink { _ in
                    confirm()
                }
                live.begin(JettyLiveCall(id: record.id, record: record, received: 0, expected: nil))
                live.end(id: record.id)
                try? await Task.sleep(for: .milliseconds(300))
                withExtendedLifetime(subscription) {}
            }

            // Assert
            #expect(live.current().isEmpty)
        }

        @Test
        func endingWithPublishNotifies() async {
            // Arrange
            let live = JettyLive()
            let record = JettyTestSupport.record(url: "https://example.com/file")

            // Act
            await confirmation(expectedCount: 2) { confirm in
                let subscription = live.changes.sink { _ in
                    confirm()
                }
                live.begin(JettyLiveCall(id: record.id, record: record, received: 0, expected: nil))
                live.end(id: record.id, publish: true)
                try? await Task.sleep(for: .milliseconds(300))
                withExtendedLifetime(subscription) {}
            }

            // Assert
            #expect(live.current().isEmpty)
        }

        @Test
        func filteredListPrefersTheLiveCall() {
            // Arrange
            let viewModel = JettyListViewModel()
            let finished = JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200)
            let liveRecord = JettyTestSupport.record(url: "https://example.com/alpha")
            let live = JettyLiveCall(id: liveRecord.id, record: liveRecord, received: 40, expected: 100)

            // Act
            let rows = viewModel.rows(in: [finished], live: [live])

            // Assert
            #expect(rows.map(\.id) == [liveRecord.id])
            #expect(rows.first?.statusText == "Sending 40%")
        }

        @Test
        func allListKeepsFinishedCallsUnderTheLiveOne() {
            // Arrange
            let viewModel = JettyListViewModel()
            viewModel.mode = .all
            let finished = JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200)
            let liveRecord = JettyTestSupport.record(url: "https://example.com/beta")
            let live = JettyLiveCall(id: liveRecord.id, record: liveRecord, received: 1, expected: nil)

            // Act
            let rows = viewModel.rows(in: [finished], live: [live])

            // Assert
            #expect(rows.map(\.id) == [liveRecord.id, finished.id])
            #expect(rows.map(\.statusText) == ["Sending", "200"])
        }

        @Test
        func searchMatchesTheSendingLabel() {
            // Arrange
            let viewModel = JettyListViewModel()
            viewModel.query = "sending"
            let finished = JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200)
            let liveRecord = JettyTestSupport.record(url: "https://example.com/beta")
            let live = JettyLiveCall(id: liveRecord.id, record: liveRecord, received: 0, expected: nil)

            // Act
            let rows = viewModel.rows(in: [finished], live: [live])

            // Assert
            #expect(rows.map(\.id) == [liveRecord.id])
        }
    }
}

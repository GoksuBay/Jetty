//
//  JettyDelayTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Delay {
        @Test
        func inactiveDelayChangesNothing() {
            // Arrange
            let delay = JettyDelay()

            // Act
            let active = delay.isActive
            let summary = delay.summary

            // Assert
            #expect(active == false)
            #expect(summary == "Off")
        }

        @Test
        func summaryListsTheActivePieces() {
            // Arrange
            var delay = JettyDelay()
            delay.startEnabled = true
            delay.startSeconds = 2
            delay.timeoutEnabled = true
            delay.timeoutSeconds = 10
            delay.slowdown = .fifty

            // Act
            let summary = delay.summary

            // Assert
            #expect(summary == "2s late · 10s timeout · 50% slower")
        }

        @Test
        func summaryCanBeOnlyTheSlowdown() {
            // Arrange
            var delay = JettyDelay()
            delay.slowdown = .twenty

            // Act
            let summary = delay.summary

            // Assert
            #expect(summary == "20% slower")
        }

        @Test
        func slowdownRates() {
            // Arrange
            let rates = [
                JettySlowdown.off,
                .twenty,
                .fifty,
                .eighty
            ]

            // Act
            let bytesPerSecond = rates.map(\.bytesPerSecond)

            // Assert
            #expect(bytesPerSecond[0] == nil)
            #expect(bytesPerSecond[1] == 40_000)
            #expect(bytesPerSecond[2] == 25_000)
            #expect(bytesPerSecond[3] == 10_000)
        }

        @Test
        func slowdownTitles() {
            // Arrange
            let off = JettySlowdown.off
            let eighty = JettySlowdown.eighty

            // Act
            let offChip = off.chipTitle
            let eightyChip = eighty.chipTitle
            let eightyTitle = eighty.title

            // Assert
            #expect(offChip == "Off")
            #expect(eightyChip == "80%")
            #expect(eightyTitle == "80% slower")
        }

        @Test
        func clampKeepsTheSecondsInsideTheAllowedRange() {
            // Arrange
            var delay = JettyDelay()
            delay.startSeconds = 0
            delay.timeoutSeconds = 90

            // Act
            delay.clamp()

            // Assert
            #expect(delay.startSeconds == 1)
            #expect(delay.timeoutSeconds == 60)

            // Arrange
            delay.startSeconds = 40
            delay.timeoutSeconds = 0

            // Act
            delay.clamp()

            // Assert
            #expect(delay.startSeconds == 30)
            #expect(delay.timeoutSeconds == 1)
        }

        @Test
        func pacerTurnsBytesIntoAPause() {
            // Arrange
            let paced = JettyPacer(bytesPerSecond: 10_000)
            let idle = JettyPacer(bytesPerSecond: nil)
            let stopped = JettyPacer(bytesPerSecond: 0)

            // Act
            let pause = paced.interval(for: 1_000)
            let fullSpeed = idle.interval(for: 1_000)
            let emptyPiece = paced.interval(for: 0)
            let zeroRate = stopped.interval(for: 1_000)

            // Assert
            #expect(abs(pause - 0.1) < 0.0001)
            #expect(fullSpeed == 0)
            #expect(emptyPiece == 0)
            #expect(zeroRate == 0)
        }

        @Test
        func slicesKeepTheWholeBody() {
            // Arrange
            let data = Data(repeating: 1, count: 20_000)

            // Act
            let pieces = JettyBodySlice.pieces(of: data)

            // Assert
            #expect(pieces.map(\.count) == [8_192, 8_192, 3_616])
            #expect(pieces.reduce(Data(), +) == data)
        }

        @Test
        func slicesOfAnEmptyBodyAreEmpty() {
            // Arrange
            let data = Data()

            // Act
            let pieces = JettyBodySlice.pieces(of: data)

            // Assert
            #expect(pieces.isEmpty)
        }

        @Test
        func oneSliceHoldsAnExactChunk() {
            // Arrange
            let data = Data(repeating: 2, count: JettyLimits.chunkSize)

            // Act
            let pieces = JettyBodySlice.pieces(of: data)

            // Assert
            #expect(pieces.count == 1)
            #expect(pieces[0] == data)
        }

        @Test
        func settingPersistsPerEndpoint() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyDelays(defaults: isolated.defaults)
            var delay = JettyDelay()
            delay.startEnabled = true
            delay.startSeconds = 4

            // Act
            store.set(delay, for: "GET example.com/file")
            let reloaded = JettyDelays(defaults: isolated.defaults)

            // Assert
            #expect(reloaded.setting(for: "GET example.com/file")?.startSeconds == 4)
            #expect(reloaded.setting(for: "GET example.com/other") == nil)
        }

        @Test
        func clearRemovesEveryDelay() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyDelays(defaults: isolated.defaults)
            var delay = JettyDelay()
            delay.timeoutEnabled = true
            store.set(delay, for: "GET example.com/file")

            // Act
            store.clear()

            // Assert
            #expect(store.all().isEmpty)
            #expect(store.setting(for: "GET example.com/file") == nil)
        }

        @Test
        func blockedCallIgnoresDelay() {
            // Arrange
            let url = URL(string: "https://delay-\(UUID().uuidString).test/file")!
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            let endpoint = JettyEndpoint.key(method: "GET", url: url)
            var delay = JettyDelay()
            delay.timeoutEnabled = true
            JettyDelays.shared.set(delay, for: endpoint)
            JettyGate.shared.setBlocked(true, endpoint: endpoint)
            defer {
                JettyGate.shared.setBlocked(false, endpoint: endpoint)
                JettyDelays.shared.remove(endpoint)
            }

            // Act
            let plan = JettyTraffic.plan(for: request)

            // Assert
            guard case .blocked = plan.step else {
                Issue.record("Expected the call to stay blocked")
                return
            }
            #expect(plan.timing == nil)
        }

        @Test
        func planCarriesAnActiveDelay() {
            // Arrange
            let url = URL(string: "https://delay-\(UUID().uuidString).test/file")!
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            let endpoint = JettyEndpoint.key(method: "GET", url: url)
            var delay = JettyDelay()
            delay.slowdown = .eighty
            JettyDelays.shared.set(delay, for: endpoint)
            defer { JettyDelays.shared.remove(endpoint) }

            // Act
            let plan = JettyTraffic.plan(for: request)

            // Assert
            guard case .send = plan.step else {
                Issue.record("Expected the call to be sent")
                return
            }
            #expect(plan.timing?.slowdown == .eighty)
        }

        @Test
        func inactiveSavedDelayIsNotAttached() {
            // Arrange
            let url = URL(string: "https://delay-\(UUID().uuidString).test/file")!
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            let endpoint = JettyEndpoint.key(method: "GET", url: url)
            JettyDelays.shared.set(JettyDelay(), for: endpoint)
            defer { JettyDelays.shared.remove(endpoint) }

            // Act
            let plan = JettyTraffic.plan(for: request)

            // Assert
            guard case .send = plan.step else {
                Issue.record("Expected the call to be sent")
                return
            }
            #expect(plan.timing == nil)
        }

        @Test
        func timeoutRemainingCountsFromTheStart() {
            // Arrange
            var delay = JettyDelay()
            delay.timeoutEnabled = true
            delay.timeoutSeconds = 5
            let start = Date(timeIntervalSince1970: 1_000)
            let later = Date(timeIntervalSince1970: 1_004)

            // Act
            let remaining = delay.timeoutRemaining(since: start, now: later)
            let disabled = JettyDelay().timeoutRemaining(since: start, now: later)

            // Assert
            #expect(remaining == 1)
            #expect(disabled == nil)
        }

        @Test
        func timeoutRemainingGoesNegativeAfterTheDeadline() {
            // Arrange
            var delay = JettyDelay()
            delay.timeoutEnabled = true
            delay.timeoutSeconds = 5
            let start = Date(timeIntervalSince1970: 1_000)
            let later = Date(timeIntervalSince1970: 1_006)

            // Act
            let remaining = delay.timeoutRemaining(since: start, now: later)

            // Assert
            #expect(remaining == -1)
        }

        @Test
        func startRemainingCountsDownAndStopsAtZero() {
            // Arrange
            var delay = JettyDelay()
            delay.startEnabled = true
            delay.startSeconds = 5
            let start = Date(timeIntervalSince1970: 100)

            // Act
            let early = delay.startRemaining(since: start, now: start.addingTimeInterval(2))
            let late = delay.startRemaining(since: start, now: start.addingTimeInterval(9))
            let disabled = JettyDelay().startRemaining(since: start, now: start.addingTimeInterval(1))

            // Assert
            #expect(early == 3)
            #expect(late == 0)
            #expect(disabled == 0)
        }

        @Test
        func failureStatusWinsOverTheHTTPCode() {
            // Arrange
            let timedOut = JettyTestSupport.record(statusCode: 200, urlErrorCode: URLError.timedOut.rawValue)
            let cancelled = JettyTestSupport.record(statusCode: 200, urlErrorCode: URLError.cancelled.rawValue)

            // Act
            let timedOutText = timedOut.statusText
            let cancelledText = cancelled.statusText

            // Assert
            #expect(timedOutText == "Timeout")
            #expect(cancelledText == "Cancelled")
        }

        @Test
        func storedCancelReplacesTheSendingRow() {
            // Arrange
            let viewModel = JettyListViewModel()
            let id = UUID()
            let liveRecord = JettyTestSupport.record(id: id, url: "https://example.com/file", duration: 0)
            let cancelled = JettyTestSupport.record(
                id: id,
                date: liveRecord.date,
                url: liveRecord.url,
                errorDescription: "cancelled",
                duration: 1,
                urlErrorCode: URLError.cancelled.rawValue
            )
            let live = JettyLiveCall(id: id, record: liveRecord, received: 0, expected: nil)

            // Act
            let rows = viewModel.rows(in: [cancelled], live: [live])

            // Assert
            #expect(rows.map(\.statusText) == ["Cancelled"])
            #expect(rows.map(\.liveStatus) == [nil])
        }
    }
}

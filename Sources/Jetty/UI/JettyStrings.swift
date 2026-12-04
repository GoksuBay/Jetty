//
//  JettyStrings.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyStrings {

    // MARK: - Common

    enum Common {
        static let jetty = "Jetty"
        static let close = "Close"
        static let cancel = "Cancel"
        static let allowRequest = "Allow request"
        static let on = "On"
        static let off = "Off"
        static let mock = "Mock"
        static let edited = "Edited"
        static let noRequestsYet = "No requests yet"
        static let allowEndpoint = "Allow"
        static let clearSearch = "Clear search"
        static let previousMatch = "Previous match"
        static let nextMatch = "Next match"
        static let copyCurl = "Copy cURL"
        static let curlCopied = "cURL copied"
        static let copyURL = "Copy URL"
        static let urlCopied = "URL copied"
        static let seeRequest = "See Request"
        static let seeResponse = "See Response"
        static let share = "Share"
        static let blocked = "Blocked"
        static let failed = "Failed"
        static let cancelled = "Cancelled"
        static let timedOut = "Timeout"
        static let placeholder = "—"
        static let shortSeparator = " · "

        static func onScoped(_ values: [String]) -> String {
            on + shortSeparator + values.joined(separator: ", ")
        }

        static func duration(_ seconds: TimeInterval) -> String {
            seconds < 1
                ? String(format: "%.0f ms", seconds * 1000)
                : String(format: "%.2f s", seconds)
        }
    }

    // MARK: - List

    enum List {
        static let setup = "Setup"
        static let clear = "Clear"
        static let clearTitle = "Clear requests?"
        static let clearMessage = "Blocked endpoints, parameter limits, modifiers, and delays are cleared too."
        static let picker = "Requests"
        static let searchPrompt = "Method, path, or status"
        static let filtered = "Endpoints"
        static let all = "All"
        static let modified = "Modified"
        static let noMatches = "No matching requests"
        static let noModified = "No modified responses"
        static let noRequestsHint = "Calls made with URLSession appear here as soon as they start."
        static let noMatchesHint = "Try a method, a part of the path, or a status code."
        static let noModifiedHint = "Blocked calls and mocked responses appear here."

        static func sending(_ percent: Int?) -> String {
            percent.map { "Sending \($0)%" } ?? "Sending"
        }

        static func endpoints(_ count: Int) -> String {
            "\(count) endpoints"
        }

        static func requests(_ count: Int) -> String {
            "\(count) requests"
        }

        static func modified(_ count: Int) -> String {
            "\(count) modified"
        }
    }

    // MARK: - Detail

    enum Detail {
        static let title = "Details"
        static let inspect = "Inspect"
        static let change = "Change behavior"
        static let copyAndShare = "Copy and share"
        static let shareCurl = "Share cURL"
        static let allowFootnote = "Off skips the next call and fails it as a network error."
    }

    // MARK: - History

    enum History {
        static let title = "Request history"
        static let delete = "Delete"
        static let clear = "Clear history"
        static let clearTitle = "Clear history?"
        static let clearMessage = "Calls for this endpoint are removed."

        static func requests(_ count: Int) -> String {
            "\(count) requests"
        }
    }

    // MARK: - Modifier

    enum Modifier {
        static let requestTitle = "Modify Request"
        static let responseTitle = "Modify Response"
        static let useRequest = "Use modified request"
        static let requestNote = "The next call sends this method, URL, headers, and body."
        static let useResponse = "Use this response"
        static let responseNote = "The app receives this status, headers, and body. The request is not sent."
        static let onlyThisParameter = "Only this parameter"
        static let onlyThisParameterOff = "Block and mock apply to every value of this endpoint."
        static let onlyThisParameterOn = "Block and mock apply only to the values below. Other values are sent."
        static let reset = "Reset response"
        static let blocked = "This endpoint is blocked. Allow it before the modifier can run."
        static let mockOn = "A response mock is on, so the app still receives that response."
        static let invalidStatus = "Use a status code from 100 to 599."
        static let request = "Request"
        static let method = "Method"
        static let url = "URL"
        static let status = "Status"
        static let statusCode = "Status code"
        static let headers = "Headers"
        static let expanded = "Expanded"
        static let collapsed = "Collapsed"
        static let name = "Name"
        static let value = "Value"
        static let addHeader = "Add header"
        static let body = "Body"
        static let findInBody = "Find in body"
        static let restored = "Headers and body restored"
    }

    // MARK: - Payload

    enum Payload {
        static let request = "Request"
        static let response = "Response"
        static let find = "Find"
        static let headers = "Headers"
        static let body = "Body"
        static let editedRequest = "Edited request"
        static let notSent = "The request was not sent."
        static let mocked = "Mocked response. The request was not sent."

        static func duration(_ text: String) -> String {
            "Duration: \(text)"
        }

        static func error(_ text: String) -> String {
            "Error: \(text)"
        }

        static func binary(_ byteCount: Int) -> String {
            "<binary \(byteCount) bytes>"
        }

        static func copied(_ title: String) -> String {
            "\(title) copied"
        }

        static func copy(_ title: String) -> String {
            "Copy \(title)"
        }
    }

    // MARK: - Setup

    enum Setup {
        static let title = "Setup"
        static let shake = "Shake"
        static let tap = "Tap the screen"
        static let floatingButton = "Floating button"
        static let section = "Open Jetty"
        static let footer = "Use one or more. At least one stays on, so the screen can still be opened."
        static let keepOne = "Keep at least one way to open Jetty."

        static func taps(_ count: Int) -> String {
            "\(count) taps"
        }
    }

    // MARK: - Delay

    enum Delay {
        static let title = "Delay / Timeout"
        static let startLate = "Start late"
        static let startNote = "The call waits, then the request is sent. A mock waits the same time."
        static let timeout = "Timeout"
        static let timeoutNote = "The call fails as a timeout when this time runs out, including a call that is already running."
        static let slowDown = "Slow down"
        static let slowNote = "The response is handed to the app more slowly. Changing it affects a call that is still running. 80% slower is the strongest."
        static let blocked = "This endpoint is blocked. Allow it before a delay can run."

        static func seconds(_ count: Int) -> String {
            "\(count) seconds"
        }

        static func late(_ count: Int) -> String {
            "\(count)s late"
        }

        static func timesOut(_ count: Int) -> String {
            "\(count)s timeout"
        }

        static func slower(_ percent: Int) -> String {
            "\(percent)% slower"
        }

        static func percent(_ value: Int) -> String {
            "\(value)%"
        }
    }
}

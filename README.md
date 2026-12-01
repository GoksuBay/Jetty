<p align="center">
<img src="Images/logo.png" alt="Jetty" width="640"/>
</p>

<p align="center">
<img src="https://img.shields.io/github/v/tag/GoksuBay/Jetty?label=version&color=blue"/>
<img src="https://img.shields.io/badge/Platforms-iOS%2016.0+-blue.svg"/>
<img src="https://img.shields.io/badge/Swift-5.9-F05138.svg?logo=swift&logoColor=white"/>
<img src="https://img.shields.io/badge/SPM-compatible-4BC51D.svg"/>
<img src="https://img.shields.io/badge/license-MIT-blue.svg"/>
</p>

Jetty inspects `URLSession` traffic from inside an iOS app. It records each call on the device, opens an inspector above the interface, and lets you block, rewrite, mock, delay, or slow a single endpoint. Nothing is uploaded. Records, blocks, modifiers, and delays stay in `UserDefaults`.

---

## 📋 Table of Contents

- [🚀 Features](#features)
- [🛠 Installation & Setup](#installation--setup)
- [⚙️ Configuration](#configuration)
- [⚠️ Limitations](#limitations)
- [⭐ Support the Project](#support-the-project)
- [📄 License](#license)

## Requirements

- **iOS 16.0+**
- **Swift 5.9+**
- **Xcode 16.0+** for the test suite

Jetty is a debug tool. Do not start it in a production build.

## Features

### 🌐 Network Inspector
- **HTTP Monitoring:** Capture `URLSession` requests and responses
- **Filtered and All:** Filtered is the default and shows one row per endpoint. All shows every stored call
- **Live Progress:** An in-flight call reads **Sending**. When `Content-Length` is known, the row shows the received percentage
- **Duration:** Under 500 ms is gray, 500 ms up to 2 s is orange, and 2 s or longer is red
- **Readable Payloads:** JSON and headers are formatted and colored. Header colors stay distinct from JSON
- **Search:** Find text in the list, in a request or response, and inside a body editor
- **Share:** Copy the URL or a cURL command
- **History:** Open the individual calls for one endpoint, swipe to delete a row, or clear that endpoint’s history

<p align="center">
<img src="Images/network-inspector.gif" alt="Opening the inspector, filtering calls, and reading a request" width="280"/>
</p>

### 🚫 Blocking
- **Per Endpoint:** Each endpoint has its own switch, on by default
- **Offline Failure:** Turning a switch off skips the call and fails it with `URLError.notConnectedToInternet`
- **Priority:** A block wins over a request modifier, a response mock, and a delay

<p align="center">
<img src="Images/blocking.gif" alt="Turning an endpoint off so the next call fails" width="280"/>
</p>

### ✏️ Modifiers
- **Request Modifier:** Replace the method, URL, headers, and body, then receive the real response. The row stays on the original endpoint
- **Response Modifier:** Return a saved status, headers, and body instead of contacting the server, including codes such as 403 and 404
- **Parameter Scope:** Limit a response mock to selected parameter values. An empty value, or `{name}`, matches every call
- **Both On:** The app receives the mock and the request is not sent

<p align="center">
<img src="Images/modifiers.gif" alt="Modifying a response, including its status code" width="280"/>
</p>

### ⏱️ Delay and Timeout
- **Start Late:** Hold a call for 1–30 seconds before it is sent. A mock waits the same amount of time
- **Timeout:** Fail the call with `URLError.timedOut` after 1–60 seconds, measured from the start of the call
- **Slow Down:** Deliver the body at 20%, 50%, or 80% slower. Changing the rate applies to a call that is already running
- **Live Updates:** A new timeout or slowdown is picked up while the call is in flight. Turning slowdown off flushes the remaining bytes

<p align="center">
<img src="Images/delay.gif" alt="Holding a call, timing it out, and slowing the response" width="280"/>
</p>

### 🚪 Opening the Inspector
- **Floating Button:** On by default. It snaps to the left or right edge and keeps the vertical position where it was released
- **Shake:** Optional
- **Repeated Taps:** Optional, from 2 to 10 taps
- **At Least One:** Setup will not turn every trigger off. A choice already saved in Setup wins over the values passed to `start(launch:)`
- **Session Memory:** Closing the inspector returns to the same screen until the app is terminated or `Jetty.stop()` is called

## Installation & Setup

### 🍃 Swift Package Manager

Add to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/GoksuBay/Jetty.git", from: "0.0.1")
]
```

Or add it through Xcode: `File` > `Add Package Dependencies` > Enter URL:

```text
https://github.com/GoksuBay/Jetty.git
```

Choose **Up to Next Major Version**, starting at `0.0.1`.

### Basic Setup

Call `start()` once, before the first `URLSession` is created. Sessions created earlier are not captured.

#### UIKit

```swift
import Jetty

func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
) -> Bool {
    #if DEBUG
    Jetty.start()
    #endif
    return true
}
```

#### SwiftUI

```swift
import SwiftUI
import Jetty

@main
struct MyApp: App {
    init() {
        #if DEBUG
        Jetty.start()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

### Launch Options

```swift
Jetty.start(
    launch: JettyLaunchOptions(
        shakeEnabled: true,
        tapEnabled: true,
        tapCount: 3,
        buttonEnabled: true
    )
)
```

| Method | Effect |
| --- | --- |
| `Jetty.start(launch:)` | Installs capture and shows the inspector entry point. |
| `Jetty.stop()` | Hides the inspector and lets traffic pass through without recording or blocking. |
| `Jetty.isRunning` | Reports whether capture is active. |
| `Jetty.clear()` | Removes records, blocked endpoints, modifiers, and delays. |

## Configuration

### Endpoints

Calls collapse to one endpoint, so a catalog or an order history does not create a row for every identifier.

Query values are dropped. Only the parameter names remain, in a stable order. `GET example.com/orders/receipts?sku=1&color=red` and the same path with different values share one endpoint.

| Segment | Endpoint piece |
| --- | --- |
| `product123` | `{productNumber}` |
| A UUID | `{id}` |
| Digits only, such as `0042` | `{id}` |
| Any other segment | Unchanged |

`registerRoutes(_:)` is optional. Use it when a segment needs a name the heuristic would not choose. A `{name}` piece matches one path segment, and a longer matching template wins.

```swift
Jetty.registerRoutes([
    "catalog/products/{productNumber}"
])
```

Register templates before the calls you want grouped.

### Status

A transport failure is shown ahead of the HTTP code. A cancelled call reads **Cancelled**. A timed-out call reads **Timeout**, even when a status code was already received. A blocked endpoint reads **Blocked**.

If the start delay is longer than the timeout, the request is not sent. A blocked endpoint ignores its delay until it is allowed again.

| Slowdown | Delivery rate |
| --- | --- |
| 20% slower | 40 KB/s |
| 50% slower | 25 KB/s |
| 80% slower | 10 KB/s |

### Storage

Jetty keeps a bounded log so `UserDefaults` stays small.

| Limit | Value |
| --- | --- |
| Stored calls | 50 newest |
| History for one endpoint | 20 newest |

Older calls are dropped. Request and response bodies are stored in full. One endpoint cannot fill the whole log. `Jetty.clear()` removes records, blocked endpoints, modifiers, and delays together. Clearing one endpoint’s history does not.

### Testing

The package uses [Swift Testing](https://developer.apple.com/documentation/testing). From the package directory:

```bash
xcodebuild \
  -scheme Jetty \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  test
```

## ⚠️ Limitations

- Background `URLSession` configurations are not captured.
- The forwarded session does not reproduce a custom cookie store or every setting of the original configuration.
- Jetty must be started before the first session is created.

## ⭐ Support the Project

You can support Jetty by starring the repository.

[![GitHub stars](https://img.shields.io/github/stars/GoksuBay/Jetty.svg?style=social&label=Star)](https://github.com/GoksuBay/Jetty)

## License

Jetty is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.

<p align="center">
  <img src="Images/logo.png" alt="Jetty" width="640"/>
</p>

<p align="center">
  <strong>An on-device network inspector for iOS.</strong><br/>
  Record, block, rewrite, mock, and delay <code>URLSession</code> traffic without leaving the app.
</p>

<p align="center">
  <a href="https://github.com/GoksuBay/Jetty/actions/workflows/tests.yml"><img src="https://github.com/GoksuBay/Jetty/actions/workflows/tests.yml/badge.svg" alt="Tests"/></a>
  <a href="https://github.com/GoksuBay/Jetty/tags"><img src="https://img.shields.io/github/v/tag/GoksuBay/Jetty?sort=semver&label=version&color=blue" alt="Version"/></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/platform-iOS%2016.0%2B-blue.svg" alt="Platform: iOS 16.0+"/></a>
  <a href="https://swift.org"><img src="https://img.shields.io/badge/Swift-5.9%2B-F05138.svg?logo=swift&logoColor=white" alt="Swift 5.9+"/></a>
  <a href="#swift-package-manager"><img src="https://img.shields.io/badge/SPM-compatible-4BC51D.svg" alt="Swift Package Manager compatible"/></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/GoksuBay/Jetty?color=blue" alt="License"/></a>
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#installation">Installation</a> •
  <a href="#usage">Usage</a> •
  <a href="#configuration">Configuration</a> •
  <a href="#contributing">Contributing</a>
</p>

---

Jetty records every call on the device and opens an inspector above the app's interface. From there, you can block, rewrite, mock, delay, or slow down one endpoint at a time. Nothing leaves the device. Records, blocks, modifiers, and delays are stored in `UserDefaults`.

> [!WARNING]
> Jetty is a debugging tool. Start it only in debug builds, never in a release build.

## Table of Contents

- [Requirements](#requirements)
- [Features](#features)
- [Installation](#installation)
- [Usage](#usage)
- [Configuration](#configuration)
- [Privacy](#privacy)
- [Limitations](#limitations)
- [FAQ](#faq)
- [Contributing](#contributing)
- [Changelog](#changelog)
- [Support the Project](#-support-the-project)
- [License](#license)

## Requirements

| | Minimum |
| --- | --- |
| iOS | 16.0 |
| Swift | 5.9 |
| Xcode | 15.0 (16.0 to run the tests) |

Jetty has no third-party dependencies.

<table align="center">
  <tr>
    <td align="center"><img src="Images/demo.gif" alt="Opening a call, editing its response, and reading the body" width="250"/></td>
    <td align="center"><img src="Images/list-endpoints.png" alt="Endpoints view with one row per endpoint" width="250"/></td>
    <td align="center"><img src="Images/list-all.png" alt="All view with every stored call" width="250"/></td>
  </tr>
  <tr>
    <td align="center"><img src="Images/list-modified.png" alt="Modified view with mocked calls" width="250"/></td>
    <td align="center"><img src="Images/list-blocked.png" alt="A blocked endpoint, dimmed and tagged" width="250"/></td>
    <td align="center"><img src="Images/details.png" alt="Details of a blocked call" width="250"/></td>
  </tr>
  <tr>
    <td align="center"><img src="Images/details-actions.png" alt="Change behavior and Copy and share actions" width="250"/></td>
    <td align="center"><img src="Images/response.png" alt="Response headers and a colored JSON body" width="250"/></td>
    <td align="center"><img src="Images/modify-response.png" alt="Modify Response with status, parameter, and headers" width="250"/></td>
  </tr>
</table>

## Features

### 🌐 Network Inspector

- **HTTP monitoring:** Captures `URLSession` requests and responses.
- **Endpoints, All, and Modified:** Endpoints, the default view, shows one row per endpoint and dims the ones that are blocked. All shows every stored call. Modified shows calls that were blocked or returned as a mock.
- **Live progress:** A running call reads **Sending**. When the response includes a `Content-Length`, the row shows the percentage received.
- **Duration:** Gray under 500 ms, orange from 500 ms to 2 s, and red at 2 s or longer.
- **Readable payloads:** JSON is pretty-printed and colored, and headers use their own colors. Binary bodies appear as their size.
- **Search:** Finds text in the list, in a request or response, and inside the body editor. A counter such as `2/5` shows the current match, and the arrows move to the previous or next match and scroll it into view.
- **Copy and share:** Copies the URL, a cURL command, or the full request or response. The cURL command can also be shared, and any part of a payload can be selected and copied.
- **Quick actions:** Touch and hold a row to open its history, copy it, or view its request or response.
- **Modifier marks:** Rows are marked **Edited** or **Mock** when a modifier is on for that endpoint.
- **History:** Lists every stored call for one endpoint. Swipe to delete a call, or clear the endpoint's history.

### 🚫 Blocking

- **Per endpoint:** Each endpoint has its own switch. All switches are on by default.
- **Offline failure:** When a switch is off, the call is not sent and fails with `URLError.notConnectedToInternet`.
- **One value:** **Only this parameter** is on Modify Response and starts off. Turn it on and edit the value to block that value alone. `product/456` can fail while `product/123` is still sent.
- **Priority:** A block takes precedence over a request modifier, a response mock, and a delay.

### ✏️ Modifiers

- **Request modifier:** Replaces the method, URL, headers, and body. The app still receives the real response, and the call stays listed under its original endpoint.
- **Response modifier:** Returns a saved status, headers, and body without contacting the server. The status can be any code from 100 to 599, such as 403 or 404.
- **Only this parameter:** On Modify Response. The switch starts off. Turn it on and edit the bordered value to limit a block or this mock to that value. Other values of the endpoint are sent. Off applies both to every value.
- **Both enabled:** The app receives the mock, and the request is not sent.
- **Quick choices:** Common methods and status codes, such as `POST` or `404`, can be picked with one tap.
- **Header editing:** Add headers, swipe to delete them, or collapse the list.
- **JSON editor:** The body is colored as you type and formatted when you finish editing.
- **Reset response:** Restores the captured headers and body. The switch, status code, and parameter rules are kept.
- **Automatic saving:** Changes are saved shortly after you stop typing and when you leave the screen. There is no Save button.

### ⏱️ Delay and Timeout

- **Start late:** Holds a call for 1 to 30 seconds before sending it. A mocked response waits for the same amount of time.
- **Timeout:** Fails the call with `URLError.timedOut` after 1 to 60 seconds, counted from the start of the call.
- **Slow down:** Delivers the body 20%, 50%, or 80% slower.
- **Live updates:** A new timeout or slowdown also applies to a call that is already running. Turning the slowdown off delivers the remaining bytes immediately.

### 🚪 Opening the Inspector

- **Floating button:** On by default. It snaps to the nearest side of the screen and keeps the height where it was released.
- **Shake:** Off by default.
- **Repeated taps:** Off by default. Requires 2 to 10 taps.
- **At least one trigger:** Setup does not allow every trigger to be turned off.
- **Session memory:** Closing the inspector and opening it again returns to the same screen. This lasts until the app is terminated or `Jetty.stop()` is called.

## Installation

### Swift Package Manager

Add Jetty to the dependencies in your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/GoksuBay/Jetty.git", from: "0.1.0")
]
```

Then add the product to your target:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "Jetty", package: "Jetty")
    ]
)
```

In Xcode, choose **File › Add Package Dependencies…**, enter the repository URL, and choose **Up to Next Major Version** starting at `0.1.0`:

```text
https://github.com/GoksuBay/Jetty.git
```

## Usage

Call `Jetty.start()` once, before the app creates its first `URLSession`. Calls made by sessions created earlier are not captured.

### UIKit

```swift
import Jetty
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        #if DEBUG
        Jetty.start()
        #endif
        return true
    }
}
```

### SwiftUI

```swift
import Jetty
import SwiftUI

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

Choose how the inspector opens:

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

These values apply only until a choice is saved in the inspector's Setup screen. After that, the saved choice takes precedence.

### API

| API | Description |
| --- | --- |
| `Jetty.start(launch:)` | Starts capturing traffic and shows the inspector's entry points. |
| `Jetty.stop()` | Hides the inspector. Traffic passes through without being recorded or blocked. |
| `Jetty.isRunning` | Returns whether Jetty is currently capturing traffic. |
| `Jetty.clear()` | Removes all records, blocked endpoints, parameter limits, modifiers, and delays. |
| `Jetty.registerRoutes(_:)` | Registers path templates that control how calls are grouped into endpoints. |

## Configuration

### Endpoints

Calls are grouped into endpoints, so a product catalog or an order history doesn't create a separate row for every ID.

Query values are ignored, and only the parameter names are kept, in a fixed order. For example, `GET example.com/orders/receipts?sku=1&color=red` and the same path with other values belong to one endpoint.

When no template applies, path segments are replaced as follows:

| Segment | Becomes |
| --- | --- |
| Letters followed by digits, such as `product123` | `{productNumber}` |
| A UUID | `{id}` |
| Digits only, such as `0042` | `{id}` |
| Any other segment | Unchanged |

To choose a segment's name yourself, register a template. A `{name}` piece matches exactly one path segment. When several templates match, the longest one is used.

```swift
Jetty.registerRoutes([
    "catalog/products/{productNumber}"
])
```

Register templates before making the calls you want grouped.

### Status

Some outcomes are shown instead of the HTTP status code:

| Outcome | Shown as |
| --- | --- |
| Endpoint is blocked | **Blocked** |
| Call was cancelled | **Cancelled** |
| Call timed out, even after a status code arrived | **Timeout** |
| Call failed without a status code | **Failed** |

If the start delay is longer than the timeout, the request is never sent. A delay set on a blocked endpoint has no effect until the endpoint is allowed again.

| Slowdown | Delivery rate |
| --- | --- |
| 20% slower | 40 KB/s |
| 50% slower | 25 KB/s |
| 80% slower | 10 KB/s |

### Storage

Jetty limits how many calls it keeps:

| Limit | Value |
| --- | --- |
| Stored calls | 50 newest |
| Calls per endpoint | 20 newest |

When a limit is reached, the oldest calls are removed. The per-endpoint limit stops a single endpoint from filling the whole log. Request and response bodies are stored in full, so large payloads take up space in `UserDefaults`.

`Jetty.clear()` removes records, blocked endpoints, parameter limits, modifiers, and delays together. Clearing one endpoint's history removes only that endpoint's calls.

## Privacy

Jetty makes no network calls of its own and collects no analytics. Captured requests and responses, including their headers and bodies, stay on the device in `UserDefaults`. Because headers can contain tokens and other credentials, keep Jetty out of release builds.

## Limitations

- Background `URLSession` configurations are not captured.
- Calls are re-sent through Jetty's own session, which doesn't copy a custom cookie store or every setting of the original configuration.
- Sessions created before `Jetty.start()` are not captured.

## FAQ

<details>
<summary><strong>Why don't my requests appear in the list?</strong></summary>

<br/>

Check the following:

- `Jetty.start()` runs before the app creates its first `URLSession`. Sessions created earlier are not captured.
- The session doesn't use a background configuration.
- The URL uses `http` or `https`.
- `Jetty.stop()` hasn't been called.

</details>

<details>
<summary><strong>Why do calls with different IDs appear as separate rows?</strong></summary>

<br/>

Jetty replaces only segments it recognizes as IDs, such as numbers, UUIDs, or letters followed by digits. Register a template with `Jetty.registerRoutes(_:)` to group other segments. See [Endpoints](#endpoints).

</details>

<details>
<summary><strong>Why does a request still fail after I set up a mock?</strong></summary>

<br/>

A blocked endpoint takes precedence over every modifier. Turn the endpoint's switch back on. A mock also needs a status code from 100 to 599. **Only this parameter** limits a block or a mock to one value; other values of that endpoint are sent.

</details>

<details>
<summary><strong>Why does the inspector open with different triggers than the ones I passed to <code>start(launch:)</code>?</strong></summary>

<br/>

A choice saved in the Setup screen takes precedence over the values passed in code. Change the triggers in Setup, or delete and reinstall the app to use the values from code again. `Jetty.clear()` does not reset Setup.

</details>

<details>
<summary><strong>Can I use Jetty in a release build?</strong></summary>

<br/>

No. Jetty is designed for debugging. Wrap the call to `Jetty.start()` in `#if DEBUG`.

</details>

## Contributing

Contributions are welcome. To propose a change:

1. Fork the repository and create a branch from `main`.
2. Make your changes and add tests for them.
3. Make sure all tests pass.
4. Open a pull request with a short description of the change.

The tests use [Swift Testing](https://developer.apple.com/documentation/testing). To run them from the package directory:

```bash
xcodebuild \
  -scheme Jetty \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  test
```

## Changelog

Release notes for each version are in [CHANGELOG.md](CHANGELOG.md).

## ⭐ Support the Project

If Jetty is useful to you, you can support it by starring the repository.

<a href="https://github.com/GoksuBay/Jetty"><img src="https://img.shields.io/github/stars/GoksuBay/Jetty.svg?style=social&label=Star" alt="Star Jetty on GitHub"/></a>

## License

Jetty is available under the MIT License. See [LICENSE](LICENSE) for details.

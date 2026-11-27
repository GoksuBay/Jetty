# Jetty

Jetty inspects `URLSession` traffic from inside an iOS app. It records each call on the device, opens an inspector above the interface, and can block, rewrite, mock, delay, or slow a single endpoint.

Nothing is uploaded. Records, blocks, modifiers, and delays stay in `UserDefaults`.

![Platform](https://img.shields.io/badge/platform-iOS%2016.0%2B-black)
![Swift](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)
![SPM](https://img.shields.io/badge/Swift%20Package%20Manager-compatible-4BC51D)
![Tests](https://img.shields.io/badge/tests-Swift%20Testing-0A84FF)
[![License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

## Contents

- [Requirements](#requirements)
- [Installation](#installation)
- [Getting started](#getting-started)
- [Inspector](#inspector)
- [Blocking](#blocking)
- [Modifiers](#modifiers)
- [Delay and timeout](#delay-and-timeout)
- [Endpoints](#endpoints)
- [Storage](#storage)
- [Testing](#testing)
- [Limitations](#limitations)
- [License](#license)

## Requirements

| | |
| --- | --- |
| Platform | iOS 16.0 or later |
| Swift | 5.9 |
| Distribution | Swift Package Manager |
| Tests | Xcode 16 or later |

Jetty is a debug tool. Do not start it in a production build.

## Installation

In Xcode, choose **File > Add Package Dependencies…** and enter:

```text
https://github.com/GoksuBay/Jetty.git
```

Or add the package to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/GoksuBay/Jetty.git", branch: "main")
],
targets: [
    .target(
        name: "YourApp",
        dependencies: ["Jetty"]
    )
]
```

Replace the branch requirement with a version requirement after the first tagged release.

## Getting started

Call `start()` once, before the first `URLSession` or Moya provider is created. Sessions created earlier are not captured.

```swift
import Jetty

func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
) -> Bool {
    Jetty.start()
    return true
}
```

`Jetty.start()` opens the inspector from the floating button. Shake and repeated taps stay off until Setup, or `start(launch:)`, turns them on.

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

A choice already saved in Setup wins over the values passed to `start(launch:)`. At least one way to open the inspector remains on. If every trigger is turned off, the floating button stays on.

| Method | Effect |
| --- | --- |
| `Jetty.start(launch:)` | Installs capture and shows the inspector entry point. |
| `Jetty.stop()` | Hides the inspector and lets traffic pass through without recording or blocking. |
| `Jetty.isRunning` | Reports whether capture is active. |
| `Jetty.clear()` | Removes records, blocked endpoints, modifiers, and delays. |
| `Jetty.registerRoutes(_:)` | Optional path templates. See [Endpoints](#endpoints). |

Closing the inspector remembers the current screen for the rest of the process. After the app is terminated, or after `stop()`, the next launch opens the request list.

## Inspector

The list has two modes. **Filtered** is the default and shows one row per endpoint, using the latest call. **All** shows every stored call, with a call that is still in flight pinned above finished rows.

A call that has not finished is labeled **Sending**. When the response advertises `Content-Length`, the row shows the received percentage. A response of unknown length stays **Sending**.

The status prefers a transport failure over the HTTP code. A cancelled call reads **Cancelled**. A timed-out call reads **Timeout**, even when a status code was already received. A blocked endpoint reads **Blocked**.

Duration is shown on a finished call:

| Duration | Color |
| --- | --- |
| Under 500 ms | Gray |
| 500 ms up to 2 s | Orange |
| 2 s and longer | Red |

From a row you can copy the URL, copy a cURL command, open the request, or open the response. Request history keeps the individual calls for that endpoint. Swipe a history row to delete it, or clear that endpoint’s history without touching the rest of the log.

The floating button snaps to the left or right edge. Its vertical position stays where it was released.

## Blocking

Each endpoint has its own switch. The switch is on by default.

Turning it off does not send the next call. The client receives `URLError.notConnectedToInternet`, and the call is stored as blocked. A block takes precedence over a request modifier, a response mock, and a delay.

## Modifiers

Open an endpoint and choose **Modify Request** or **Modify Response**.

A request modifier replaces the method, URL, headers, and body of the next call. The row remains on the original endpoint, so the list does not split when the URL changes.

A response modifier returns the saved status, headers, and body instead of contacting the server. Status codes such as 403 and 404 are accepted. A code outside 100…599 is not delivered.

A response modifier can be limited to parameter values. An empty value, or a value written as `{name}`, matches every call. When both modifiers are on, the app receives the mock and the request is not sent.

Edits are kept per endpoint. Changing the body waits briefly before it is saved. Leaving the screen writes the draft immediately.

## Delay and timeout

**Delay / Timeout** is on the endpoint’s detail screen. The three controls are independent and off by default.

| Control | Range | Behavior |
| --- | --- | --- |
| Start late | 1–30 seconds | Waits, then sends the request. A mock waits the same amount of time. |
| Timeout | 1–60 seconds | Fails the call with `URLError.timedOut`, measured from the start of the call. |
| Slow down | 20%, 50%, 80% | Delivers the body more slowly. 80% slower is the strongest. |

If the start delay is longer than the timeout, the request is not sent. Changing the timeout or the slowdown applies to a call that is already running. Turning slowdown off flushes the remaining bytes. A blocked endpoint ignores its delay until it is allowed again.

Slowdown rates, measured from a reference pace of about 50 KB/s:

| Setting | Delivery rate |
| --- | --- |
| 20% slower | 40 KB/s |
| 50% slower | 25 KB/s |
| 80% slower | 10 KB/s |

## Endpoints

Calls collapse to one endpoint so a catalog or an order history does not create a row for every identifier.

Query values are dropped. Only the parameter names remain, in a stable order. `GET example.com/orders/receipts?sku=1&color=red` and the same path with different values share one endpoint.

Path segments are normalized when no template is registered:

| Segment | Endpoint piece |
| --- | --- |
| `product123` | `{productNumber}` |
| A UUID | `{id}` |
| Digits only, such as `0042` | `{id}` |
| Any other segment | Unchanged |

`registerRoutes(_:)` is optional. Pass templates when a segment needs a name the heuristic would not choose. A `{name}` piece matches one path segment. A longer matching template wins over a shorter one.

```swift
Jetty.registerRoutes([
    "catalog/products/{productNumber}"
])
```

Register templates before the calls you want grouped. The app does not need to register routes for the heuristic above.

## Storage

Jetty keeps a bounded log so `UserDefaults` stays small.

| Limit | Value |
| --- | --- |
| Stored calls | 50 newest |
| History for one endpoint | 20 newest |
| Stored body | 4,000 characters |
| Captured payload | 3,500 bytes |

Older calls are dropped. A truncated body is marked in the inspector. One endpoint cannot fill the whole log: history past the per-endpoint limit is discarded before the global limit is applied.

`Jetty.clear()` removes records, blocked endpoints, modifiers, and delays together. Clearing one endpoint’s history does not.

## Testing

The package uses [Swift Testing](https://developer.apple.com/documentation/testing). From the package directory:

```bash
xcodebuild \
  -scheme Jetty \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  test
```

Tests follow Arrange, Act, Assert. They cover routing, storage, modifiers, delay, launch rules, and the list. They do not drive the SwiftUI screens.

## Limitations

- Background `URLSession` configurations are not captured.
- The forwarded session does not reproduce a custom cookie store or every setting of the original configuration.
- Large or streamed bodies are capped before they are stored.
- Jetty must be started before the first session is created.

## License

Jetty is released under the [MIT License](LICENSE).

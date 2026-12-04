# Changelog

All notable changes to Jetty are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **Only this parameter** is on Modify Response and starts off. Turning it on limits a block or a response mock to the values in the bordered fields. Other values of that endpoint are sent.
- **Modified** on the main list shows calls that were blocked or returned as a mock.

## [0.0.2] - 2026-12-02

### Changed

- Constants, storage keys, and UI text are defined in one place each. Behavior and saved data are unchanged.

## [0.0.1] - 2026-12-01

### Added

- On-device network inspector for `URLSession` traffic, with Filtered and All views, live progress, history, and search.
- Per-endpoint blocking that fails calls with `URLError.notConnectedToInternet`.
- Request modifiers and response mocks, including parameter-scoped mocks.
- Start delay, timeout, and slowdown for each endpoint.
- Floating button, shake, and repeated-tap triggers for opening the inspector.
- Endpoint grouping with optional route templates.

[Unreleased]: https://github.com/GoksuBay/Jetty/compare/0.0.2...HEAD
[0.0.2]: https://github.com/GoksuBay/Jetty/compare/0.0.1...0.0.2
[0.0.1]: https://github.com/GoksuBay/Jetty/releases/tag/0.0.1

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

AiUseBar is a macOS menu bar app (LSUIElement) that monitors AI API usage across Minimax, Kimi, and GLM. Built with Swift Package Manager, targeting macOS 13+.

## Build Commands

```bash
# Build debug
swift build

# Build release (for packaging)
swift build -c release

# Run tests
swift test

# Run a single test
swift test --filter ProviderParsingTests

# Package as .app + DMG
./scripts/package-dmg.sh
```

The DMG script builds release, creates an `.app` bundle with `LSUIElement=true` (menu bar only, no dock icon), and produces a UDZO DMG in `build/`.

## Architecture

### Module Structure

- **AiUseBarCore** (`Sources/AiUseBarCore/`): Pure Swift library. Domain models, API providers, caching, alerts, keychain access.
- **AiUseBarApp** (`Sources/AiUseBarApp/`): SwiftUI executable. `App` entry point, `MenuBarExtra`, settings window, observable state.
- **AiUseBarCoreTests** (`Tests/AiUseBarCoreTests/`): XCTest unit tests.

### Data Flow

```
AiUseBarApp.swift
  └─ RefreshService.refresh()
       └─ withTaskGroup: each provider.fetchUsage() concurrently
            └─ BaseUsageProvider.fetchUsage() (or override)
       └─ UsageCacheService.save(snapshots)
       └─ ThresholdAlertEngine.evaluate() → NotificationService.notify()
  └─ UsageStore.apply(results, fallback)
       └─ MenuBarContentView / menu bar text updates
```

### Key Components

**Providers** (`Sources/AiUseBarCore/Providers/`)
- `BaseUsageProvider`: Abstract base with common Bearer auth, HTTP status handling, and lenient JSON parsing (`parseUsage` tries multiple field names and nested `data` keys).
- `MinimaxProvider`: **No API key required** — uses only a GroupId query parameter (default hardcoded in `APIEndpointConfig`). Overrides `fetchUsage` to skip auth. Custom parsing for `model_remains` array where `current_interval_usage_count` actually means *remaining*.
- `KimiProvider`: Uses `POST` with a JSON body (`["scope": [...]]`). Reads the full `Authorization` header (e.g. `Bearer <token>`) from Keychain under account `kimi_authorization`. Custom parsing for nested `usages` → `detail`/`limits` structure, extracting both a 5-hour interval and weekly quota.
- `GLMProvider`: Standard GET with Bearer auth. Reads `glm_api_key` from Keychain.

**Settings & Configuration**
- `APIEndpointConfig`: Reads platform parameters from `UserDefaults.standard` (keys: `api_param_minimax_group_id`, `api_param_kimi_scopes`, `api_param_glm_query`). The Minimax GroupId defaults to a hardcoded value.
- `AppSettings`: Thresholds and refresh intervals (default warning 80%, critical 95%).
- `SettingsView`: `@AppStorage` for simple params, `KeychainService` for secrets. Secrets are saved on "Save Settings" button click.

**State**
- `UsageStore`: `@MainActor ObservableObject`. Bridges Core results to SwiftUI. Persists the selected provider (which platform shows in menu bar) in `UserDefaults`.
- `menuBarSummaryText`: Formats the selected provider's usage for the menu bar. Falls back to "Err" / "--" on errors.

**UI**
- `AiUseBarApp`: `MenuBarExtra` with `.window` style. The menu bar text uses a fixed `frame(width: 120)` and `.monospacedDigit()` to prevent width jitter.
- When the menu opens, `frozenMenuBarSummaryText` freezes the display to avoid anchor recalculation during provider switching.
- Auto-refreshes every 30 seconds.
- `SettingsWindowController`: Singleton managing an `NSWindow` with `SettingsView`. Calls `NSApp.activate(ignoringOtherApps: true)` before bringing to front because LSUIElement apps have unstable activation order.

**Notifications**
- `NotificationService` guards against calling `UNUserNotificationCenter` when running outside an `.app` bundle (e.g. `swift run`), which would crash.

## Testing Notes

Tests in `AiUseBarCoreTests` use `@testable import AiUseBarCore`. `ProviderParsingTests` modifies `UserDefaults.standard` in `tearDown` to avoid cross-test leakage. When adding new provider parsing, add tests for both the provider-specific schema and the fallback to `super.parseUsage`.

## Important Constraints

- **Swift tools version**: 5.9
- **No Info.plist in repo**: The DMG script generates it at package time with `LSUIElement=true`.
- **Minimax requires no key**: Do not add keychain requirements for Minimax. It uses only a GroupId URL parameter.
- **Keychain account constants**: `KimiProvider.authorizationKeychainAccount` = `"kimi_authorization"`, GLM uses `"glm_api_key"`.
- **Menu bar width**: Keep `frame(width: 120)` on the menu bar `Text` to prevent popover anchor movement.

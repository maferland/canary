# Canary

macOS menu bar app monitoring GitHub CI/PR status. Built with SwiftUI + Swift Package Manager.

## Build & Run

- `swift build` — build
- `swift test` — run tests
- After building: `pkill -9 -x Canary; cp .build/debug/Canary Canary.app/Contents/MacOS/Canary && codesign --force --sign - Canary.app && open Canary.app` — always restart the app when changes are ready so the user can see them

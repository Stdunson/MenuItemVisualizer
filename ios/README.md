# MenuLens iOS app

SwiftUI, iOS 17+. The layout follows `docs/client-architecture.md`.

## Open the project

The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen), so it is not committed.

```
brew install xcodegen
cd ios
xcodegen generate
open MenuLens.xcodeproj
```

Run the tests with Cmd+U, or:

```
xcodebuild test -scheme MenuLens -destination 'platform=iOS Simulator,name=iPhone 15'
```

## What is here so far

- `RootTabView`: Scan, Saved and Settings tabs, each a placeholder for now
- `WarningCode`: the 20 codes shared with the server
- `APIDTOs`: Codable request and response types for the server API

The bundle ID is a placeholder (`com.example.MenuLens`) until the app name is final.

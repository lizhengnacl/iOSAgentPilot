# iOSAgentPilot

A native SwiftUI client for AgentPilot. The iOS app mirrors the web frontend in `/Users/bytedance/code/AgentPilot` with four primary surfaces: conversation, history, workspace, and settings.

## Features

- Conversation stream over WebSocket with user, assistant, thinking, tool, system, error, confirmation, and question messages.
- Message composer with slash command suggestions, quick prefixes, interrupt, reload, and new-session actions.
- Session history with status filters, task details, delete/clear actions, and resumable follow-up prompts.
- Workspace browser for current workdir files, image/text previews, Git changes, per-file diff preview, stage/unstage, AI commit-message generation, and commit.
- Settings for server address, TLS, appearance, CLI type, CLI command, workdir picker, confirm mode, CLI start/restart, and new session.

## Connect to AgentPilot

Run the AgentPilot server, then open the iOS app and configure the host and port in Settings. Use `127.0.0.1:3101` on the iOS Simulator when the backend runs on the same Mac; use the Mac LAN IP when testing on a physical device.

## Open in Xcode

Open `iOSAgentPilot.xcodeproj`, select the `iOSAgentPilot` scheme, then run it on an iPhone simulator.

## Build from Terminal

```sh
xcodebuild -project iOSAgentPilot.xcodeproj -scheme iOSAgentPilot -destination 'generic/platform=iOS Simulator' -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

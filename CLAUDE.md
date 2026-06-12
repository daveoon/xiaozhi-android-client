# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Flutter app (Dart package `ai_assistant`, display name "AI-LHHT") — a multi-platform client for the Xiaozhi AI voice assistant, plus Dify and MiniMax text providers. Targets Android, iOS, Web, Windows, macOS, Linux. Code, comments, and log output are predominantly in Chinese.

### Directory layout
Main Dart code is in `lib/`: `screens/` (pages), `widgets/` (reusable UI), `services/` (API, websocket, audio integrations), `providers/` (state), `models/` (data objects), `utils/` (shared helpers). Tests are in `test/` and mirror the feature or service under test. Platform projects live in `android/`, `ios/`, `macos/`, `windows/`, `linux/`, `web/`. App images/icons are currently root-level files (e.g. `robot_3.png`); declare new Flutter assets in `pubspec.yaml`. Documentation is a separate VitePress site under `documents/`.

## Commands

```bash
flutter pub get        # install dependencies
flutter analyze        # static analysis (flutter_lints)
flutter test           # run all tests in test/
flutter test test/minimax_test.dart   # run a single test file
flutter run            # launch on selected device/emulator
flutter build apk      # Android build; build ios / web / windows / macos / linux for others
```

Docs site (separate VitePress project under `documents/`): `cd documents && pnpm install && pnpm docs:dev`.

Run `flutter analyze` after any Dart change and `flutter test` before submitting.

## Architecture

### Three conversation providers
The app abstracts over three backends, keyed by `ConversationType { dify, xiaozhi, minimax }` (`lib/models/conversation.dart`). Each provider is a parallel triple:

| Type | Config model | Service | Transport |
|------|--------------|---------|-----------|
| `xiaozhi` | `models/xiaozhi_config.dart` | `services/xiaozhi_service.dart` | WebSocket + Opus audio (real-time voice + text) |
| `dify` | `models/dify_config.dart` | `services/dify_service.dart` | HTTP REST (text + image upload) |
| `minimax` | `models/minimax_config.dart` | `services/minimax_service.dart` | HTTP, OpenAI-compatible chat completions |

When adding/changing a provider, expect to touch all three layers plus `ConfigProvider`, the settings UI, and `conversation_type_screen.dart`.

### Screen-level dispatch (`screens/chat_screen.dart`)
`ChatScreen` is the central hub. It holds three nullable service fields (`_xiaozhiService`, `_difyService`, `_minimaxService`) and, in `initState`, initializes only the one matching `widget.conversation.type`. `_sendMessage` and the UI then branch on that same type. Note the three services are constructed differently:
- `XiaozhiService(...)` — singleton via factory; `ChatScreen` registers `_handleXiaozhiMessage` as a listener and drives voice with `startListening`/`stopListening`/`abortListening`.
- `DifyService.create(...)` — async factory (resolves the device id first).
- `MiniMaxService(...)` — plain constructor.

The `Conversation.id` is used as the per-message `sessionId` passed to Dify/MiniMax.

### Per-service behavior
- **DifyService** maintains a persisted `sessionId → Dify conversation_id` map (`SharedPreferences` key `dify_conversation_map`), lazily loaded behind a `Completer`. Offers blocking `sendMessage` and SSE `sendMessageStream`; uploads images via multipart `uploadFile` (returns a `file_id` referenced in later messages). On a `404 "Conversation Not Exists"` it drops the stale id and retries with a fresh conversation. URLs are normalized (`ws/wss → http/https`, trailing slashes stripped).
- **MiniMaxService** keeps in-memory per-session chat history (`_sessionHistory`) for multi-turn context; `clearConversation`/`forceNewConversation` reset it. No persistence.
- **XiaozhiService** is event-driven (see below); text and audio both arrive as `XiaozhiServiceEvent`s.

### State management — `provider` package
Three `ChangeNotifier`s registered in `MultiProvider` in `lib/main.dart`:
- **`ConfigProvider`** — holds separate `List`s of each provider's configs; persisted to `SharedPreferences` as JSON string lists (`xiaozhiConfigs`, `difyConfigs`, `minimaxConfigs`). Contains backward-compat migration from the old single `difyConfig` key. Also derives a synthetic device MAC address from the device ID (md5) for Xiaozhi.
- **`ConversationProvider`** — conversations + per-conversation message lists. Persisted to `SharedPreferences` (`conversations`, `messages_<id>`). Image message files live on disk under the app documents dir at `conversations/<id>/images/`; deleting a conversation deletes that directory. Supports soft-delete/restore of the last deleted conversation.
- **`ThemeProvider`** — light/dark theme mode.

A single config (referenced by `Conversation.configId`) can back multiple conversations.

### Xiaozhi voice pipeline
The most involved subsystem:
- `XiaozhiService` (`services/xiaozhi_service.dart`) is a **singleton** (`factory` caches `_instance`). It emits typed `XiaozhiServiceEvent`s (connected, textMessage, audioData, voiceCallStart/End, etc.) to registered listeners. Has distinct chat vs. voice-call modes.
- `XiaozhiWebSocketManager` wraps the `web_socket_channel` connection with auto-reconnect (3s) and conditional-import for web vs. io.
- `AudioUtil` (`utils/audio_util.dart`) handles Opus encode/decode (16kHz mono, 60ms frames) via `opus_dart`/`opus_flutter`, recording via `record`, and PCM playback via `flutter_pcm_player`. Opus and the recorder/player are initialized once in `main()` before `runApp`.

### Entry point notes (`lib/main.dart`)
`main()` does ordered async setup before `runApp`: system UI (edge-to-edge), permission requests (mic/storage/bluetooth), Chinese timeago locale, Android high-refresh-rate, Opus init, audio init, then `ConfigProvider`. `enableDebugTools` const gates a `/test` debug route.

## Conventions
- Persistence is `SharedPreferences` JSON throughout; models implement `fromJson`/`toJson`/`copyWith`. Keep new persisted fields backward-compatible (null-tolerant in `fromJson`).
- Keep network/websocket/audio/persistence logic in `services/` and `utils/`, not in `screens/`. Keep UI components small enough to reuse from `lib/widgets/`.
- Follow Dart/Flutter defaults from `package:flutter_lints/flutter.yaml`: two-space indentation, `lower_snake_case.dart` file names, `UpperCamelCase` classes/widgets, `lowerCamelCase` methods/variables/provider fields.
- Do not commit API keys, tokens, or private server endpoints; config models hold these at runtime only. Keep sample/config values generic.

## Testing
Use `flutter_test` for unit and widget coverage. Name tests after the behavior under test (e.g. `minimax_test.dart`, `widget_test.dart`); label integration-style checks clearly (e.g. `minimax_integration_test.dart`). Run `flutter test` before submitting and `flutter analyze` whenever Dart code changes.

## Commits & PRs
History mixes short messages (`Update README.md`), Chinese update messages, and occasional Conventional Commit style (`feat: add MiniMax AI as third conversation provider`). Prefer concise, imperative messages; use `feat:`/`fix:`/`docs:` prefixes when helpful. PRs should include a clear description, a linked issue when available, screenshots or recordings for UI changes, and notes about platform-specific testing.

# AGENTS.md

Operating manual for coding agents. Prefer this file over guessing, and prefer `VoiceCoachSelfTest` when a prose doc and a contract disagree. Put one-off task detail in the chat, not here.

## What this repo is

Local-first **Ichido**: a SwiftUI speaking-practice studio for **macOS 26+** and **iOS 26+** (Swift 6.2). Both apps share one codebase. Record or import takes, run on-device acoustic analysis and optional transcription, and persist a private library. Not a web app. Recordings are never uploaded.

## Layout

| Area | Path | Notes |
| --- | --- | --- |
| DSP / reports / ASR | `Sources/VoiceCoachCore/` | No SwiftUI, AppKit, or session persistence. Linux-buildable when AVFoundation is absent |
| Session domain / persistence | `Sources/VoiceCoachSession/` | Foundation only. Depends on Core, not on the app |
| App UI / capture | `Sources/VoiceCoachApp/` | The Mac app, and the views and services the iPhone app shares: `App/`, `Application/`, `Navigation/`, `Features/`, `Services/`, `Support/`, `DesignSystem/`, `Visualization/`, `Models/`, `PreviewSupport/` |
| iPhone app | `ios/` | `Ichido.xcodeproj` compiles most of `Sources/VoiceCoachApp/` plus the phone screens in `ios/Ichido/`. See **iPhone app** below |
| Unit tests | `Tests/VoiceCoachCoreTests/`, `Tests/VoiceCoachSessionTests/` | Swift Testing |
| App coordination tests | `Tests/VoiceCoachAppTests/` | macOS-only save and rejection checks |
| Contract smoke | `Sources/VoiceCoachSelfTest/main.swift` | Acoustic and report invariants. Do not grow this for ordinary unit tests |
| Bundle resources | `Resources/` | Packaged by `scripts/build-app.sh` |
| iPhone docs | `docs/ios/` | Decisions, open questions and research for the iPhone app |
| Marketing site | `website/` | Static promo site at https://ichido.app/. See `docs/marketing-website.md` |
| Scripts | `scripts/`, `script/build_and_run.sh` | Use these. Do not invent build steps |
| Model conversion | `tools/sound-comparison/` | Python run by `scripts/setup-sound-comparison.sh` in a temporary uv env. Not part of the app |

**Naming:** The UI has three nouns. A **practice** is a `CoachingSession` (a one-off recording, a retry stack, or a Mimic). A **take** is a Core `PracticeSession` inside it. A **reference** is the optional `MimicReference`; a practice that has one is shown **With reference**. Do not rename those storage types. Do not use “recording” as a noun for library items, or “reference practice” and “quick practice” as names. Modes stay **Listen & Repeat** and **Speak Along**; **Transcript** and **Words** are unchanged. Before changing user-facing strings, read `docs/brand/messaging.md`.

## Dependency rules

- Dependencies point inward: App → Session → Core. Core never imports App or Session.
- Persisted types live in Session. Acoustic and export types live in Core. Transient selection state lives in App.
- SwiftUI views call `AppModel` actions. They do not write files, launch transcription, or own AVFoundation objects.
- Platform services enter through `AppDependencies` protocols.
- A storage-format or report-JSON change needs a focused regression test in the same change. When a report key or acoustic invariant changes, extend SelfTest in that same change.

## Commands

Run from the repo root. Scripts prefer the Xcode toolchain when it is present.

```sh
./scripts/test.sh --self-test     # DSP + report JSON, after Core/report/transcription changes
./scripts/test.sh                 # Core + Session unit tests
./scripts/test.sh --all           # Every test on the Mac, plus SelfTest. Not in CI
./script/build_and_run.sh         # Dev app. Flags: --debug --logs --telemetry --verify
./scripts/test-ios.sh             # iPhone app and every test in a temporary simulator. CI job `ios`
./scripts/build-ios.sh            # iPhone app for the simulator, unsigned, without tests
./scripts/build-app.sh            # Local bundle; ad-hoc unless --developer-id
./scripts/render-previews.sh      # SelfTest + DEBUG layout PNGs in build/previews
./scripts/setup-transcription.sh  # Optional local ASR (~714 MB). Not in CI or cloud unless asked
./scripts/setup-sound-comparison.sh [lite|full|all]  # Optional Sound comparison engines (126 / 519 MB). Needs uv. Not in CI
```

- Cloud and Linux agents: see **Cursor Cloud specific instructions**. Do not build or run `VoiceCoachApp` there.
- AVFoundation builds need `--disable-sandbox` (already set in `build-app.sh` and `render-previews.sh`).
- A `v*` tag runs `.github/workflows/release.yml`, which publishes through `.github/workflows/notarize.yml` (Developer ID, notarize, staple, appcast). Missing signing or notary secrets fail the job. No ad-hoc fallback. Notarize `workflow_dispatch` does not publish a release.
- ASR override: `VOICE_COACH_NEMO_SPEECH_PATH`.
- If macOS blocks on an unaccepted Xcode license, the human runs `sudo xcodebuild -license`. Agents cannot accept it.
- Optional Words chat smoke, only when asked and Apple Intelligence is ready. Not part of CI: `VOICE_COACH_TEST_LOCAL_CHAT=1 ./scripts/test.sh --unit --filter liveDeviceModelSmoke`.

## Verification

| Change | Check |
| --- | --- |
| Core or report shape | `./scripts/test.sh --all` |
| Insight selection or progress | `./scripts/test.sh --all`, then Take and Mimic Compare previews |
| Session or persistence | `./scripts/test.sh` plus a focused persistence test |
| App UI or layout | `./scripts/render-previews.sh` on macOS. If you cannot run it, say the UI was not visually verified |
| Anything under `Sources/` | `./scripts/test-ios.sh` too, since the iPhone app compiles it. CI does not build the Mac app |
| iPhone UI | Run it in the simulator, in light, dark and a large text size. Say what needs a real iPhone |
| Live Mac UI | `docs/PEEKABOO.md` after a local build. Not a CI job |
| Website | `node scripts/check-website.mjs` and `node scripts/build-website.mjs`. Not part of CI. See `docs/marketing-website.md` |
| Release | `docs/RELEASE.md` |

Synthetic tests do not prove microphone, headphone, system-audio, or route behavior. Smoke-test those on a Mac when audio routing changes.

## Product constraints

- **Local-first:** No recording-upload path. Update checks and optional model downloads may use the network. The privacy line is “No account. No recording uploads. No analytics.” followed by that network sentence. Do not shorten it to “never uses the internet.”
- **Not medical:** HNR and CPP are acoustic coaching signals. Do not diagnose, claim diaphragm proof, grade accents, or certify fluency. Report JSON must not contain `baseline`, `throat`, or `please`.
- **Platform:** `Package.swift` and `Resources/Info.plist` target **macOS 26**, and `Package.swift` and the Xcode project target **iOS 26**. Do not lower either without an explicit product decision.
- **Materials:** System chrome may use Liquid Glass (`.glass`, `.glassProminent`, `ControlGlass`). Content panels stay on `.desktopPanel` / `.studioCard` (regularMaterial). Honor Reduce Transparency and Reduce Motion through `Studio` / `StudioMotion`.
- **Save gate:** Missing, empty, or near-silent audio fails before save, as does successful transcription with no recognized text or words. Rejected captures leave no library entry and no temporary audio. A missing `nemo-speech` binary is soft: valid audio still saves, with a notice.
- **Identity:** The visible name is Ichido. Keep bundle id `com.gowtham.voicecoach`, `Application Support/VoiceCoach`, preference keys, and the Swift target names.

## iPhone app

- Shared code stays in `Sources/`. A screen that only makes sense on a phone goes in `ios/Ichido/`. Use `#if os(macOS)` for a small difference inside a shared view, and split the file when the difference is large.
- `ios/Ichido.xcodeproj` compiles every file in `Sources/VoiceCoachApp/` except those in its **Mac-only files** list. When you add a Mac-only file there, add it to that list.
- Platform names and calls that differ (`NSWorkspace`, pasteboard, "Mac" or "iPhone" in a sentence) go through `Support/Platform.swift` and `HostDevice`.
- There are no tabs. Library is the root, and `RootView` pushes every other screen from `AppState.path`. Sheets are only for picking or sharing something.
- `AppState` connects the parts and owns where the person is. `SoundPlayer` is the only thing that plays sound, and `TakeRecorder` is the only thing that records and saves a take. A view asks them or `AppModel`; it never holds an audio object or writes a file. `AppModel` is not `@Observable`, so read the open practice through `AppState`, which passes its changes on.
- A take is written to `Drafts/` before it is saved. The draft goes away only after the library has the take, so a failed save or a closed app loses nothing.
- What a phone adds to a practice (start mode, hidden words, take numbers, partial takes) is the optional `state` in the session index. Older builds and the Mac app ignore it.
- `InsightPicker` decides the one thing Practice says about a take. Weak evidence leaves the space empty.
- Colors, spacing and card styles come from `Style/PhoneStyle.swift` and the asset catalog.
- `Debug/SimulatorRig.swift` gives the simulator a pretend microphone, transcripts and app audio from a folder in `ICHIDO_RIG`, and opens any screen directly. It is compiled only for Debug simulator builds.
- The bundle id is `com.gowtham1729.ichido`. The library has the same format and folder name as on the Mac, inside the app's own container, and is kept out of iCloud backups. Libraries do not sync.
- Not on iPhone: the menu bar, Parakeet, Sounds, and Words chat.
- **Record iPhone audio** (`Services/DeviceAudioCapture.swift`) uses ScreenCaptureKit. It needs iOS 27, a real iPhone and an Xcode with the iOS 27 SDK; elsewhere the row is hidden. Only the stream's audio output is attached, never the screen or the microphone. `ios/Info.plist` holds the `screen-capture` background mode it needs.
- Run in Xcode uses the Release configuration, because audio analysis is about 60 times slower in Debug.
- The simulator has no Apple transcription. Suggested phrases, transcripts and word timing need a real iPhone.

## Report contracts

- The in-app export uses `ReportFormatter.makeReport`. `makeCompactReport` exists for older contract tests and is not a UI control.
- JSON contours are 24 values: `contour_semitones` and `contour_relative_db`.
- `cppDB` is computed and must stay out of report JSON. `cpp_db` is forbidden. Voice quality exports as `hnr_db`.
- Dense `acousticFrames`, waveform, and spectrogram stay in the per-take analysis file, not the exported report.
- Word metrics come from `AcousticFrameData` via `WordAcousticAnalyzer`, not from the downsampled contours.

## Persistence

Root: `~/Library/Application Support/VoiceCoach/`

- `session-library.json` is schemaVersion **3**, a thin index of session metadata and take stubs. Versions 1–2 migrate on load. One backup file is kept per old version.
- `Sessions/<sessionUUID>/take-<takeUUID>.analysis.json` holds the `AnalysisResult` plus transcript and words, including a Mimic reference.
- Audio is `take-<takeUUID>.wav` or `…-imported.wav`. Mimic reference audio is `reference.wav`.
- Sound comparison (optional `sounds` key in the take's analysis file, still analysis schemaVersion 1 so older builds ignore it): per engine id, the take's `comparisons` against its Reference (engine version, per-word results, aligned sounds with times) and, on the Reference take, the cached `referenceAnalyses` (FR-11). Since engine version `eng_r3` a Reference analysis also holds `wordFrames`: the Reference's ZIPA encoder frames inside each timed word (standardised, L2-normalised, base64 little-endian Float16, about 50 KB per second of word audio) for the word DTW. Results and analyses from another engine version are ignored and recomputed. Retranscribing the Reference drops its cached analyses and the takes' comparisons. Deleting an engine (`AppModel.deleteSoundEngine`) removes its folder and every result it made, nothing else.
- Engines live outside practice folders in `SoundComparison/<lite|full>/`: `manifest.json`, `<model>.mlpackage`, `<model>-vocab.json`, `<model>-substitutions.json` (`full` only: the restricted substitution table, committed in `tools/sound-comparison/substitutions/`), and `compiled/` (`.mlmodelc`, made on first use). `scripts/setup-sound-comparison.sh` converts them from the original Hugging Face weights with `tools/sound-comparison/convert.py`. Always run them with `.cpuAndGPU`.
- Renames and Mimic style edits rewrite the thin index only. A new or changed take also writes its analysis file.
- `keepsRecordings == false` replaces prior takes and deletes their WAV and analysis files after a successful save. New recordings keep every valid take. A legacy replace-only folder prompts before the next save.
- A Mimic session always keeps `reference.wav` and every attempt. The replace path must not run when `mode == .mimic`. Deleting an attempt deletes that take only, not the reference.
- Deleting a Mimic removes its folder. Deleting a recording removes that take’s audio and analysis after the index save succeeds. Settings cleans empty leftover folders.
- Captures are 48 kHz mono PCM, auto-stop around 90s, with a discard/analyze gate around 0.6s. A recorded take is trimmed in place to its speech plus 0.25s on each side before analysis (`SilentEdges`); imported audio is never trimmed.
- Mimic reference sources are import, Mac system-audio capture, and **Use as reference…**. Reference capture is system output only (Core Audio process tap), uses the same gates, and requires `NSAudioCaptureUsageDescription`. In-app reference capture is shipping.
- **Listen & Repeat** plays the reference, then records. **Speak Along** plays the reference while the microphone records. `beginRecording` must not stop that reference playback.

## Visual reference

`docs/screenshots/` is the committed layout reference. Open the matching PNG before asking what a screen looks like. These are real captures of Ichido 0.0.3, from before the three-column layout: Home, Library, the Practice list and sidebar Recents are now one practice list (sidebar filters, list, open practice), so `01-home.png`, `02-library.png` and `03-mimics.png` are out of date until refreshed. Historical filenames containing `mimic` are kept so existing links work. If a label disagrees with the code or `docs/brand/messaging.md`, follow those. Refresh a capture when that screen’s layout or labels change. `build/previews` is synthetic and stays gitignored.

| File | Screen |
| --- | --- |
| `01-home.png` | Home |
| `02-library.png` | Library |
| `03-mimics.png` | Practice list |
| `04-mimic-practice.png` | Practice with reference |
| `05-mimic-compare.png` | Compare |
| `06-mimic-analysis.png` | Analysis |
| `07-take.png` | Take |
| `08-settings.png` | Settings |
| `08b-settings-transcription.png` | Settings → Transcription |
| `08c-settings-experiments.png` | Settings → Experiments |
| `08d-settings-library.png` | Settings → Library |
| `09-new-mimic.png` | New reference practice |
| `09b-new-mimic-phrases.png` | New reference practice → Choose phrases |
| `09c-new-mimic-long-audio.png` | Choose phrases → Full timeline with a late phrase selected |
| `10-recording.png` | Recording |
| `11-words.png` | Words |

## Cursor Cloud specific instructions

`.cursor/environment.json` runs `scripts/cloud-agent-install.sh`, which builds the Linux Swift targets only (`VoiceCoachSelfTest`). Do not build or run the Mac app here.

The promo site needs Node. `node scripts/check-website.mjs` and `node scripts/build-website.mjs` verify it. `node scripts/serve-website.mjs` previews `website/` locally. GitHub Actions deploys `dist/` to Firebase Hosting project `ichido-511210` on push to `main`. The public site is https://ichido.app/.

## Boundaries

- Do not commit `.build/`, `build/`, or personal recordings. Keep `docs/screenshots/`.
- Ask before adding a dependency, lowering the deployment target, or adding network or cloud analysis.

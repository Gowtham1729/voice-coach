# AGENTS.md

Ichido is a private speaking-practice app built with SwiftUI and Swift 6.2. **iPhone is the only active product** (iOS 26+). Use a Mac to run Xcode, iOS simulators and a connected iPhone.

**The macOS app is frozen at v0.0.8.** Keep its binaries, Sparkle appcast, download links and legacy source intact. Skip Mac compatibility work, tests, builds, maintenance and releases unless explicitly requested. Core, Session and shared App code remain active for iPhone.

**Keep v0.0.8 as GitHub Latest.** Both `appcast.xml` and `Ichido-macOS.dmg` use `releases/latest/download/`. Even a release without a `v` prefix can break both links if it becomes Latest. Pushing a `v*` tag triggers a Mac release through `.github/workflows/release.yml` and `notarize.yml`.

Keep iPhone releases separate. Never use a `v*` tag for iPhone. Preserve signing, TestFlight setup and the Xcode Cloud manifest at `ios/Ichido.xcodeproj/xcshareddata/xcodecloud/manifest.json`. Confirm TestFlight availability for the build linked to the exact commit SHA. CI success, a merge or an archive alone cannot confirm delivery.

## Where to work

Dependencies run App → Session → Core. Keep the bundle ID `com.gowtham1729.ichido`, Swift target names and preference keys stable.

- `ios/Ichido/` contains phone screens, navigation and audio coordination. See `docs/ios/` for decisions, screenshots and device checks, and **Test data** below before trying a screen.
- `Sources/VoiceCoachApp/` contains shared UI, transient state and services. `ios/Ichido.xcodeproj` compiles it except for the **Mac-only files** list. Inject platform services through `AppDependencies`. Use `Support/Platform.swift` and `HostDevice` for platform differences.
- `Sources/VoiceCoachSession/` owns persisted types and storage. It depends only on Foundation and Core.
- `Sources/VoiceCoachCore/` owns acoustic analysis, transcription and reports. Keep it Linux-buildable without AVFoundation and free of UI and session persistence.

## Product and UI

Read `docs/brand/messaging.md`, especially **On iPhone**, before changing copy. A **practice** (`CoachingSession`) contains **takes** (`PracticeSession`) and an optional **reference** (`MimicReference`). Keep those storage names. Use **With reference** for the badge. Never call a library item a recording, “reference practice” or “quick practice”.

On iPhone, each saved take is a **Recording**, named by its number. **Record** starts the mic and **App audio** records another app. Their VoiceOver labels are “Record voice” and “Record app audio”, and what each turns on is in its hint. Add no helper text under a button that repeats a label or an obvious control. Keep errors and safety notes. Keep **Reference**, **Compare**, **Transcript** and **Words**. The reference and a recording play separately. Only a button that names a word, such as **Compare “Friday”**, plays two versions, and only of that word.

- Library anchors one navigation stack. `RootView` follows `AppState.path`. Use sheets only for picking or sharing. No tabs. Imports, filters and Settings live in Library’s one **More** menu.
- Practice lists its recordings newest first. The screens of a recording carry its ID in `Route`, so Compare, playback and Back never drift to another one. There is no selected take on screen.
- Read the open practice through `AppState`, which forwards changes from `AppModel`. Views request actions. They never write files, launch transcription or own audio objects.
- Use `Style/PhoneStyle.swift` and the asset catalog. Reserve Liquid Glass for system controls. Honor Reduce Motion and Reduce Transparency.
- `InsightPicker` selects at most one insight. Show none when evidence is weak. HNR and CPP are coaching signals. Never diagnose, claim diaphragm proof, grade accents or certify fluency.

Keep analysis and optional transcription on device. Never add a recording upload path. Use this wording for the iPhone privacy statement.

> No account. No recording uploads. No analytics. Ichido uses the internet only to download speech models from Apple.

Share one item from one take at a time. When a practice hides words, omit **Report** and require a second deliberate tap to share audio because it contains the hidden words.

## Audio and saving

- Only `SoundPlayer` plays audio. Only `TakeRecorder` records and saves takes. **Record** always records without playback. Allowing the microphone, opening a screen, coming back to the app or the second half of a double tap never starts it. Keep decoding the older start modes, which only the Mac app still offers.
- Capture 48 kHz mono PCM. Discard below 0.6 seconds and stop at 90 seconds. Before analysis, trim recorded speech with `SilentEdges`, keeping 0.25 seconds on each side. Never trim imports automatically.
- Write to `Drafts/` first. Work on a copy. Keep recoverable drafts across failed saves and app exits. Remove the draft after the library commits, explicit discard or rejection.
- If a call, headset disconnect or backgrounding interrupts recording, save usable audio as a partial take. Leave the selected take unchanged.
- Never save missing, empty or near-silent audio. Reject a successful transcription with no recognized text or words. Rejection leaves no library entry or temporary audio. Unavailable transcription alone should allow valid audio to save.
- References come from import, **Use as reference…** or **App audio**. Hide the latter unless ScreenCaptureKit is available on a real iPhone with iOS 27+ and an iOS 27+ SDK build. `Services/DeviceAudioCapture.swift` attaches only audio output, never screen or mic. Keep `screen-capture` in `ios/Info.plist`.
- A Live Activity shows a running **App audio** recording. `CaptureLiveActivity` owns it through `CaptureStatusShowing`, and recording must work the same without it. Its state holds only the capture ID and the time, never an app, title or transcript. Every Stop goes through `AppModel.stopCapture(_:)`, which ends only the recording with that ID and never starts one. The time follows the frames in the file, not the clock.
- **Create practice** saves one phrase and opens the practice. Never ask about the full clip afterwards. The clip a phrase is cut from stays in `WorkingClips/<clipUUID>/` only until that save, an explicit delete, or 24 hours after someone leaves it. Write the practice’s ID to the clip before the library commits and delete the clip after. At launch, delete a clip only when its practice is in the library with a reference that opens. A failed or cut-off save keeps the clip. Only an explicit **Keep for 24 hours** restarts that time. Never keep a silent capture or an unfinished import. Deleting a clip never touches saved practices or the original file.
- `ios/IchidoShare/` is the share extension. It takes one local audio or video file, never a link, and only copies it to the App Group inbox in `ios/SharedClips/`. It never opens the library or the app. `SharedClipOpener` opens the file in Choose a phrase when nothing would be interrupted. The file’s ID becomes the working clip’s ID. Remove the file only once that clip is written as ready, was left or can’t be used. Test scenarios never read the inbox.

## Library and report contracts

Keep `Application Support/VoiceCoach/` inside the app container, excluded from iCloud backups. Libraries do not sync.

- If `libraryLoadFailed` is true, show the load error and leave all files untouched. Block writes, cleanup, the sample, and draft and clip recovery until the library loads. Never overwrite an unreadable index with an empty library.
- A new library gets one sample practice. An existing index means the library isn’t new, even when it is empty, so a deleted sample never returns. Test scenarios never add it.
- `session-library.json` is a thin schemaVersion 3 index of metadata and take stubs. Migrate versions 1–2 on load with one backup per old version. Optional `state` stores start mode, hidden words, take numbers and partial takes.
- Store audio under `Sessions/<sessionUUID>/` as `take-<takeUUID>.wav`, `take-<takeUUID>-imported.wav` or `reference.wav`.
- Write `take-<takeUUID>.analysis.json` for each new or changed take, including the reference. Analysis schemaVersion 1 holds results, transcripts and words. Preserve optional `sounds` data. Renames and style edits touch only the index.
- iPhone always appends takes, even for legacy `keepsRecordings == false`. Never replace attempts in `.mimic`. Commit the index before deleting files. Removing a take deletes only its audio and analysis. Keep the reference and other takes. Removing the whole practice removes its folder.
- Export with `ReportFormatter.makeReport`. Keep `makeCompactReport` for legacy tests. Both `contour_semitones` and `contour_relative_db` contain 24 values each. Use `WordAcousticAnalyzer` with `AcousticFrameData` for word metrics.
- Export `hnr_db`. Keep computed `cppDB`, dense `acousticFrames`, waveform and spectrogram out of reports. Report JSON must never contain `cpp_db`, `baseline`, `throat` or `please`.

## Verification

Run the repo scripts from the root. Only a human can accept the Xcode license.

| When | Command |
| --- | --- |
| Unsigned Debug simulator build without tests | `./scripts/build-ios.sh` |
| iPhone or shared code changes, including `Sources/` | `./scripts/test-ios.sh` builds and runs tests in a temporary iPhone simulator |
| Changes to shared acoustic, transcription or report contracts | Run `./scripts/test.sh --self-test` **in addition to** `./scripts/test-ios.sh` |

- Add focused regression tests under `Tests/` for storage format or report JSON changes. Update `Sources/VoiceCoachSelfTest/main.swift` in the same change for report keys or acoustic invariants. Prefer its contracts over conflicting prose. Keep ordinary tests in `Tests/`.
- PRs to `main` run `shared` (Linux Swift tests and SelfTest) and `ios` (simulator tests) in `.github/workflows/ci.yml`.
- Check changed UI in light and dark mode and at large Dynamic Type sizes. See **Test data** below.
- Use a real iPhone for Apple transcription, suggested phrases, word timing, mic, headphones, route changes and device audio. Xcode Run uses Release for analysis speed. Report automated, simulator and physical checks separately, including what remains unverified.

## Test data

Don't build your own fixtures or record by hand to see a screen. Two tools already exist.

**Test scenarios** open a temporary library in the app, on a simulator or an iPhone: `empty-library`, `sample-practices` or `my-recordings` (a copy of up to 12 practices from the Mac). This builds, installs and opens one.

```sh
scripts/scenario.sh <simulator or iPhone UDID> [scenario]
```

| File | What is in it |
| --- | --- |
| `ios/Ichido/Scenarios/Scenarios.swift` | The three cases, the launch argument `-ichido-scenario <id>` and library switching |
| `ios/Ichido/Scenarios/SampleLibrary.swift` | Made-up practices. Add a state you need here |
| `ios/Ichido/Scenarios/ScenarioViews.swift` | Orange banner and Settings → Test scenarios |
| `scripts/scenario.sh` | Build, install, copy the Mac practices and launch |
| `Tests/VoiceCoachAppTests/ScenariosTests.swift` | Scenarios load and never open the real library |

- Scenarios exist only behind `ICHIDO_SCENARIOS` in builds installed from a Mac, never from TestFlight or the App Store. UserDefaults settings are shared with the real app.
- The repo is public. Keep Mac recordings, names and transcripts out of git, fixtures, screenshots in PRs and reports.
- Never pass `--remove-existing-content` to `devicectl`. It erases the app's whole data on the iPhone, including the real library. Back up `Library/Application Support/VoiceCoach` before writing to the app's container by hand.

**Simulator rig** (`ios/Ichido/Debug/SimulatorRig.swift`, Debug simulator builds only) fakes the mic, its permission, transcripts and other apps' sound, and opens a given screen. Use it to test recording or to jump straight to one screen. Its environment variables start with `ICHIDO_RIG`.

## Coordination and boundaries

- Gowtham sets priorities and makes product decisions. The Mac orchestrator owns follow-through across agents, from assignment through verified delivery and cleanup. At startup reconcile active Ichido tickets, running agents and open PRs. Resolve routine blockers within scope and surface unresolved ones promptly.
- Assign complex implementation work to Claude Code using Opus 5.6 unless Gowtham requests another model. Verify the selected model when starting the agent.
- For parallel Herdr work, the orchestrator verifies its own Codex terminal in `hc ls --table` and checks for one live `ichido-supervision` helper. On Gowtham’s Mac, if absent and available, run `~/.local/bin/ichido-supervise <orchestrator-terminal>` from the project root. The helper checks active work every ten minutes and exits with its parent. Workers must never start a second monitor.
- Give each agent the verified coordinator address for `hc send` reports on progress, blockers and delivery. Follow up directly on missing reports and check CI and device state independently. Never treat a quiet terminal as proof of completion.

- At kickoff, match the task to one Ichido IOS Linear ticket or create it if missing. Record the goal, how to verify it and the Agent label. Include the ticket ID in each handoff. Report meaningful progress, blockers, PR links and test results on that card as they happen, directly or via the orchestrator.
- Use In Progress during active work, In Review for CI or a pending decision, and Done after verification and any requested review. The orchestrator follows up on stalled work, checks the exact revision and delivery, and alerts Gowtham when a test is ready or his help is needed. Keep routine updates in Linear.
- Coordinate phone installs across worktrees. Identify the current test owner before replacing a build. Verify the signed revision and launch, and tell the orchestrator when the phone changes hands so nobody tests a stale build.
- Before marking a fix Done in Linear, leave one short comment on its ticket. Explain in plain language what went wrong, what you changed and how you verified the improvement. Mention any remaining uncertainty. If you lack Linear access, send the text to the orchestrator to post. Check for an existing summary to avoid duplicates.
- After verifying delivery and cleanup, the orchestrator closes the finished task's agent and tab. Leave active work and conversations still being used for review open.
- Give agent tabs descriptive task names. Run at most three simulators at once across all agents, and fewer builds when the Mac is busy. Before finishing, close your own simulators, remove temporary devices and scratch builds, and retain review evidence. Leave other workspaces and user devices alone.
- Give each parallel implementation its own Git branch and worktree. Keep the main checkout for coordination. Reviewers can use read-only snapshots. Before integration, check changes against current main, resolve overlaps and retest the exact revision. Use your own simulator by UDID and delete it after your runs. Assign one person or agent to install on the physical iPhone.
- Ask before adding dependencies, lowering deployment targets or introducing network or cloud analysis. Never commit `.build/`, `build/` or personal recordings. Keep `docs/screenshots/`.
- Reserve “Update checks and optional model downloads may use the network.” for the legacy Mac website only. See `docs/marketing-website.md` for `website/` changes.
- Run `node scripts/check-website.mjs` and `node scripts/build-website.mjs` separately from PR checks. Preview with `node scripts/serve-website.mjs`. Pushes to `main` deploy `dist/` to Firebase Hosting project `ichido-511210` at https://ichido.app/.

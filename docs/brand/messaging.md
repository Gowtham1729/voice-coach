# Ichido messaging guide

## Core identity

- **Name:** Ichido
- **Pronunciation:** approximately ee-chee-doh
- **Descriptor:** Your private speaking room.
- **Website headline:** Speaking practice. At your own pace.
- **Website introduction:** Practice a language. Rehearse a talk. Hear yourself back, and with a reference, get one thing to try next.
- **Page title:** Ichido | Private speaking practice for Mac.

## Product description

Ichido is a native Mac app for private speaking practice. Record yourself, practice with a reference, and explore the words behind a phrase. Review measured delivery, replay a moment, and keep another take alongside it. Audio, transcripts, and analysis stay on your Mac.

## Short descriptions

- **One line:** Private speaking and language practice for Mac.
- **Short bio:** A phrase. A clip. Your own voice. Listen, explore the words, repeat, and compare with Ichido, your private speaking room for Mac.
- **Practice with a reference:** Bring a reference, listen closely, and record your version. Compare timing, pitch shape, and loudness, then try another take.
- **Words:** Optional, experimental language help beside your transcript. Explore meanings, grammar, synonyms, and translations on your Mac.

## Language and naming

Use **Ichido** in prose and **ichido.** in the website wordmark. Keep the period as visual punctuation, outside product names, file names, and sentences where it would confuse readers. Ichido means one time; the story is inspired by mō ichido, once more. Do not claim that Ichido alone translates to “again” or “once more.” It is a multilingual practice product, rather than a Japanese-only course.

The app has three nouns: a **practice** is the thing you come back to, a **take** is one recording of your voice inside it, and a **reference** is optional audio you practice against. A practice with a reference shows a **With reference** badge. Do not call library items “recordings”, and do not name features “Reference practice” or “Quick practice”. **Words** is the language inspector. Modes for a practice with a reference are **Listen & Repeat** and **Speak Along**. The website sequence is Listen → Understand → Repeat → Review; Understand is the optional Words step. The app sequence is Listen → Repeat → Review. **Review** has two views: **Compare** (your take against the reference) and **This take** (your take on its own). Historical release files and internal Swift names stay as they are for compatibility, including Mimic.

### Shared product terms

Use this guide for the app, website, README, and release notes. Marketing may explain a feature, but must keep its product name and controls recognizable.

| Term | Meaning and use |
| --- | --- |
| Practice | The thing you come back to: a title, its takes, and optionally a reference. A one-off recording is a practice with one take. |
| Take | One recording of your voice inside a practice. Numbered and dated. Do not label it an attempt or a recording. |
| Reference | Optional audio a practice is compared against: an imported clip, captured Mac audio, or one of your own takes. |
| With reference | The badge and filter for practices that have a reference. |
| New practice / New practice with reference… | File menu actions (⌘N, ⇧⌘N). **Record take** (⌘R) adds a take to the open practice. |
| Use as reference… | Makes a take the reference of a new practice. |
| Recording | A state (“Recording…”), not a noun for library items. |
| Listen & Repeat | The reference plays first, then recording starts. |
| Speak Along | The reference plays while the microphone records. Recommend headphones. |
| Transcript | Recognized text from a recording or reference. |
| Words | Optional language help beside the transcript. Chat requires Apple Intelligence. |
| Practice next | One measured practice target, a single word, when enough words match reliably. |
| Capture Mac audio | Capture what the Mac is playing as a reference. |
| Menu bar | The Ichido icon in the menu bar. Settings → General has **Show Ichido in the menu bar**. |
| Menu bar panel | The Ichido panel in the menu bar, for capturing Mac audio or recording without opening the main window first. It is titled **Ichido**, not “Quick practice”. |
| Record my voice | Menu bar action that starts a recording. |
| Capture Mac audio | Also the menu bar action. **Stop and review** ends it and opens the trim sheet. **Cancel capture** and **Discard capture** drop it. |
| Clip ready | A captured menu bar clip is waiting. **Review** opens the trim sheet. **Discard** removes it. The menu offers **Review capture…**. |
| Return to practice | Menu bar action that brings back a practice already in progress. |
| Quit confirmation | **Keep working** is the default. **Quit anyway** discards audio that is not saved yet. |
| Settings → Transcription | Choose the speech engine and spoken language. |
| Settings → Experiments | Enable Words. |

The optional Understand step introduces **Words**. **Your private speaking room.** is the shared descriptor. **Speaking practice. At your own pace.** is the current website headline.

### On iPhone

On iPhone, **Practice** is the activity and **Recording** is the learner’s saved voice. A practice lists its **Recordings** by number, newest first. **Reference** is the example. A practice without a reference or a name is **Free speech**. The app opens with a **Sample** that can be deleted for good.

| Label | Meaning |
| --- | --- |
| Record | Starts the microphone. VoiceOver says “Record voice”, with the hint “Starts your microphone.” No caption, modes or countdown. |
| App audio | Records another app through screen sharing. VoiceOver says “Record app audio”, with the hint “Uses screen sharing. Your microphone stays off.” No caption. |
| Record app audio | The control for Control Center, the Lock Screen and the Action button. Opens Ichido at Apple’s sharing prompt. It never stops a capture. |
| From Files… / From Photos… | Imports in Library’s **More** menu. |
| Round play button | The same for the reference and every recording. The symbol changes between play and pause, without a word beside it. VoiceOver names the action and the clip, such as “Play reference”. |
| Play clip | Plays the sound around the selection, from the line on the waveform if it was moved. Becomes **Pause clip** and **Resume clip**. The round button under the waveform always plays only the selection, and VoiceOver calls it “Play selection”. |
| Suggested phrases | Phrases recognized in the clip. They never change the selection by themselves. **Your selection** brings back the range set by hand. |
| Create practice | Saves the selected part of a clip and opens the practice. Its cue is “Only the selection is saved.” It is the last step, so ask nothing after it. |
| No recordings yet | Stands in for the list under **Recordings** until the first one is saved. Says nothing else, because **Record** is right below it. |
| Recording 2 | One recording: its words, its charts beside the reference, and one player. **More** has Measurements, Share… and Delete recording…. |
| Reference / Recording 2 | The voice to listen to, in the player. The words on screen belong to it. |
| Compare | **Words**, **Pitch**, **Timing** and **Emphasis** at the top of a recording that has a reference. The views need no title. When the clips can’t be compared, one sentence there says why. It names the clip and never its words. |
| Compare “Friday” | Plays one word in two clips, the reference or earlier recording first. Always name the word. When the transcripts differ, the button names both: “Thursday” then “Tuesday”. |
| Use as reference… | Makes a new practice from a recording. Hold the recording in Practice, or use Practice’s **More**. |
| Keep for 24 hours / Delete full clip… | Asked only when someone leaves a clip before creating a practice. |
| Stopped early | A recording that a call or leaving the app ended. |

Say what stays when something is deleted. While words are hidden, use the practice’s number in every title and question. The Mac terminology above stays unchanged.

## Interface writing

- Write for the task at hand. Give the next action before background detail.
- Use familiar words and short, complete sentences. Avoid promotional language, forced encouragement, and explanations of internal architecture.
- Keep one explanation per decision. Do not repeat instructions already clear from nearby labels or controls.
- Use sentence case for labels and actions. On Mac, keep the established **Listen & Repeat** and **Speak Along** mode names.
- Label recorded text **Transcript**; reserve **Words** for language help. Use **take** for one attempt on Mac and **recording** on iPhone.
- Name actions by their result: **Play selection**, **Retry saving**, **Clear chat**. Use an ellipsis when the user must choose something before the action proceeds.
- Describe optional features precisely. Rephrasing exercises changes their wording, not the measured targets or selected coaching actions.
- State deletion scope, audio retention, privacy, and AI limitations plainly. Brevity must not hide consequences or imply abilities the app does not have.

## Website direction

The public site is https://ichido.app/. Lead with what Ichido is for: a language someone is learning, a talk they are rehearsing, or their own words. Warm paper, expressive type, and the cobalt ribbon are the current opening. The ribbon is decorative. It is not a measurement and it does not use the microphone.

Show the real app when a section is about a product surface. The current overview is Listen, Understand, Repeat, Review, with Understand as the optional Words step. Layout, navigation labels, and section order can change with the page. Product names and the limits below still apply.

## Proof and limits

Show the actual app and describe what people can do. Mark synthetic recordings and illustrative chat responses as examples. The launch film is the current walkthrough. Do not present older footage as the current Ichido interface. Do not invent testimonials, social proof, or outcome claims. A later demo or campaign needs its own brief and evidence.

Practice with a reference offers one measured target, a single word, when enough words reliably match. Practices without a reference show measurements. Neither pathway grades an accent, certifies fluency, nor supplies phoneme-level pronunciation correction.

Words is off by default and requires available Apple Intelligence. It uses text, cannot hear audio, and may answer incorrectly. Chats clear when the app quits, when the user clears the chat, when the recording is deleted, or when experiments are turned off. Translation and transcription language support vary; optional models may need downloads.

The privacy statement is **No account. No recording uploads. No analytics.** Recordings and processing stay on the Mac; updates and optional model downloads use the network. Do not shorten this to “never uses the internet.”

## Distribution copy

Free while in early access. macOS 26+. Apple Silicon recommended. On the public site, name Ichido, the current version (0.0.8), and macOS 26+, with a download button. Open the disk image, drag Ichido into Applications, open it from Applications, and microphone permission can stay in the installation disclosure. Do not mention notarization, Developer ID, Gatekeeper, signing, or the Mac App Store there, and do not add a notarization FAQ. Use the current GitHub release and the stable ZIP alias. The release also builds a disk image with Ichido beside Applications. The public download points at the stable `Ichido-macOS.dmg` alias (published since 0.0.6). Sparkle keeps the versioned zip. Do not promise seamless updates without an installed-build test. Tag releases stay notarized; that record lives in `docs/RELEASE.md` and the notarize workflow, not in visitor-facing website copy.

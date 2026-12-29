# AI feedback from one recording

GOW-14 · iPhone · 28 December 2026 · [PR 156](https://github.com/Gowtham1729/voice-coach/pull/156) at `d79d6b4`

**Recommendation.** Lead Share with **Copy prompt**. A learner can ask for one change to try next without giving a chat app their voice or words. Keep file exports separate.

## Before the change

Product Design audit with the synthetic Sample practices scenario on an iPhone 17 simulator. The supplied `share-light.png` shows an earlier player. These captures check the current route.

| [1. Recording details](screenshots/ai-sharing/01-details.png) | [2. More](screenshots/ai-sharing/02-menu.png) | [3. Share](screenshots/ai-sharing/03-share.png) |
| --- | --- | --- |
| ![Recording 2 beside its reference](screenshots/ai-sharing/01-details.png) | ![Share first in More](screenshots/ai-sharing/02-menu.png) | ![Three equally weighted export formats](screenshots/ai-sharing/03-share.png) |

1. **Clear scope.** [Details](../../ios/Ichido/Takes/RecordingDetailsScreen.swift) follows the selected recording ID. A reference can be visible beside it. The Share row is below the chart, off the first screen.
2. **Short route.** More puts Share first. Neither entry suggests how to ask for feedback.
3. **Unclear choice.** [Sharing at the audited revision](https://github.com/Gowtham1729/voice-coach/blob/d79d6b4a24be91ee0a63f2b0dcea863344b693f3/ios/Ichido/Takes/Sharing.swift) names the recording and exports one item. Both share screenshots put Audio first. The user must choose a format and invent the question. “Available text” understates the [JSON report](../../Sources/VoiceCoachCore/Reports/ReportFormatter.swift), which can include the transcript and individual timed words. The instruction above the list repeats the task. A half-height sheet risks pushing choices below the fold at large text sizes.

## What the receiving apps document

- **[ChatGPT uploads](https://help.openai.com/en/articles/8555545-uploading-files-audio-and-videos-to-chatgpt)** support a question with an attachment, including TXT or JSON, and describe comparing two files. Mobile availability varies. WAV is listed for eligible paid plans and supported models. A successful attachment does not establish that the model can transcribe or hear it. No universal iPhone multi-file count is assumed.
- **[Gemini on iPhone](https://support.google.com/gemini/answer/14903178?co=GENIE.Platform%3DiOS)** lets signed-in users type a prompt and add supported files from Files, up to ten per prompt where available. Google lists ten minutes of total audio at the base limit and excludes audio from ZIPs. This page gives no iOS guarantee for a particular WAV or JSON file.
- **[Apple’s extension rules](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/ExtensionScenarios.html)** let receivers filter types and counts. [ShareLink messages](https://developer.apple.com/documentation/swiftui/sharelink/init%28item%3Asubject%3Amessage%3Apreview%3Alabel%3A%29) depend on activity support. Neither consumer guide promises an iOS destination, prompt prefill or delivery of mixed items. [OpenAI](https://developers.openai.com/api/docs/guides/audio-chat-completions) and [Google](https://ai.google.dev/gemini-api/docs/audio) describe programmatic audio input separately. API examples establish no app behavior.
- **Privacy.** [ChatGPT data controls](https://help.openai.com/en/articles/7730893-data-controls-in-chatgpt) cover training and retention separately. [Google](https://support.google.com/gemini/answer/13594961?hl=en) describes retention and possible human review. Treat pasted text and attached files as disclosures. Never promise deletion by the recipient.

## Decision and implementation plan

1. Lead with **Copy prompt** and a short explanation of the speaking drill. State “Measurements only. No audio or transcript.” **Preview prompt** starts collapsed and reveals the exact text on demand. Only **Copy prompt** writes to the [local clipboard](https://developer.apple.com/documentation/uikit/uipasteboard/optionskey) for five minutes. **Copied** briefly confirms the tap and tells the learner to paste in their AI chat. Ichido opens no destination and makes no request.
2. Use aggregate measurements from one complete, reliable recording, including how its ending level compares with its start. Even matched-word pacing would disclose something about a second clip. Leave it in Compare. Omit names, IDs, recognized text, audio, saved targets and reference data, including when words are hidden. Ask for one measured observation, a drill and a listening check. Allow audio only if separately attached and accessible. Ask the model to acknowledge uncertainty and avoid pronunciation, accent, fluency and health judgments.
3. **Synthetic example.** A 5 s recording has a single 800 ms pause. An illustrative answer could be “The pause may be intentional. Try the same line twice, shortening just that pause the second time. Which version makes the next idea easier to follow?” No recipient was contacted.
4. **Fallback.** Plain text works without a Share extension, file support or an audio plan. For more detail, deliberately choose one file, save to Files and attach inside a compatible chat. State that Report can expose words. With words hidden, omit Report and require a second tap for audio. Keep the chart available. Avoid a bundle or automatic reference comparison, which would disclose another clip and depend on mixed-file support.
5. Add focused iPhone tests for the payload, exclusions, missing measurements and quality gates. Check copy, file selection, cancellation, hidden words, light, dark and large text on one simulator with synthetic data. Stop at the system interface. Physical devices, actual receivers and AI output stay unverified.

## Verification

For the simplified sheet on [PR 160](https://github.com/Gowtham1729/voice-coach/pull/160), check that opening Share and toggling Preview leave the clipboard unchanged. Verify that the collapsed sheet conceals the question and numbers, including from accessibility labels. Compare the expanded text with the copied text, then check the confirmation and its return to **Copy prompt**. Repeat with words hidden.

The results and screenshots below cover the earlier, always-visible prompt at `4a8f222`.

All four [SharingTests](../../Tests/VoiceCoachAppTests/SharingTests.swift) passed with Xcode 27.3, `-jobs 2` and `-only-testing:IchidoTests/SharingTests`. The same iPhone 17 simulator on iOS 27.3 ran the synthetic scenario.

1. Opened Share from More and from the details row. Checked [light](screenshots/ai-sharing/04-feedback-light.png), [dark](screenshots/ai-sharing/06-feedback-dark.png) and [large text](screenshots/ai-sharing/11-large-copy.png). The button wraps at the largest accessibility size.
2. Opening the sheet did not copy the prompt. After [Copy prompt](screenshots/ai-sharing/05-copied.png), all 291 characters matched the visible question and measurements. Opening another recording left the clipboard unchanged. The local-only flag and five-minute expiry were checked in code. Expiration and cross-device behavior were not timed or tested.
3. Cancelled the separate Report and Chart image sheets. With [words hidden](screenshots/ai-sharing/19-hidden.png), the accessibility tree omitted the practice name, spoken text and Report action. The first Audio tap [asked again](screenshots/ai-sharing/21-audio-check.png). The second opened the system sheet for Recording 1 audio. Cancelled without choosing a destination. Closing and reopening Share restored the warning. Spoken VoiceOver feedback remains unchecked.

# AI feedback from one recording

GOW-14 · iPhone · 28 December 2026 · [PR 156](https://github.com/Gowtham1729/voice-coach/pull/156) at `d79d6b4`

[PR 160](https://github.com/Gowtham1729/voice-coach/pull/160) puts **Ask AI…** below the recording player and Compare. One tap opens iPhone sharing with a question about a speaking drill. Copying from a separate file picker took too many steps.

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

1. Show one quiet row on [Recording details](../../ios/Ichido/Takes/RecordingDetailsScreen.swift) for complete recordings with reliable measurements. Explain the drill, scope and risk before the tap. VoiceOver includes “No audio or transcript” in the value even with hints off.
2. Freeze one plain string from the opened recording’s ID. Include only duration, speaking time, internal pauses and available pitch range and ending level. Omit names, IDs, paths, targets, transcript, words, audio, report, reference and other takes. Even a matched-word timing comparison would reveal something about a second clip. Keep it in Compare.
3. Hand that string to the [system picker](https://developer.apple.com/documentation/uikit/uiactivityviewcontroller) with [people suggestions excluded](https://developer.apple.com/documentation/uikit/uiactivityviewcontroller/excludedactivitysectiontypes). Apps choose whether to [accept text](https://developer.apple.com/documentation/bundleresources/information-property-list/nsextension/nsextensionattributes/nsextensionactivationrule/nsextensionactivationsupportstext). Selecting an action can release text immediately. Ichido never picks a destination, submits a request, constructs a provider URL or reports delivery.
4. Replace [system Copy](https://developer.apple.com/documentation/uikit/uiactivityviewcontroller/excludedactivitytypes) with [Copy question](https://developer.apple.com/documentation/uikit/uiactivity). For review first, use **More → Share… → Review question**. Both copy actions use the same string and set a [local five-minute expiry](https://developer.apple.com/documentation/uikit/uipasteboard/optionskey) only on request. A recipient may retain pasted text.
5. Keep files separate. Choose one audio file, chart or report deliberately. When words are hidden, omit Report and require a second tap for Audio. Neither action adds anything to the question.

**Synthetic example.** For one internal pause of 800 ms, a useful answer might be “The 800 ms pause may be deliberate. Repeat the line twice in ten seconds, shortening that pause once. On replay, which version gives the next idea room?” This is an illustration.

## Verification

Run [SharingTests](../../Tests/VoiceCoachAppTests/SharingTests.swift) with `-jobs 2 -only-testing:IchidoTests/SharingTests`. Check an older recording beside a reference, hidden words, missing values, interruptions, poor signal, the exact question and picker exclusions. All five passed on an iPhone 17 simulator with Xcode and iOS 27.3.

Use Sample practices. Open Ask AI, cancel and retry. Check for one Copy question and no standard Copy. Compare the copy with the exact review text. Opening, reviewing and cancelling must leave the clipboard untouched. Check expiry, light and dark appearance, accessibility sizes, the spoken value and the hidden file safeguards.

**Device checks are pending.** With approval and synthetic data only, test ChatGPT, Gemini, Claude, Grok and Perplexity separately. Record the revision, OS and app version, visibility, taps, exact received text, confirmation, cancellation and reply location. Distinguish editable drafts, immediate actions, paste only and blocked routes. Check fresh-chat paste separately. Require a supplied number with its unit, a feasible 10-second drill and a specific listening cue on replay. An installed app or a completed share alone proves no integration.

# Ichido iPhone UI review

The first column summarizes [Apple’s Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/). The examples show Ichido’s design choices.

| Apple guidance | Pass in Ichido | Fail in Ichido |
| --- | --- | --- |
| [Settings](https://developer.apple.com/design/human-interface-guidelines/settings) — Choose useful defaults. Keep task choices close to the task. | Settings shows the transcription language for new practices. Choose **Speak Along** in Practice. | Switching recording mode requires a trip to Settings. |
| [Typography](https://developer.apple.com/design/human-interface-guidelines/typography) — Use built-in text styles to show what matters most. | Use SwiftUI `.headline` for a heading, `.body` for the transcript and `.footnote` for supporting text. | The version number competes with **Language**, or the transcript uses tiny fixed text. |
| [Layout](https://developer.apple.com/design/human-interface-guidelines/layout) — Align related items and use space to separate groups. | Settings row titles share a leading edge. The language note sits close to its row. | The note looks attached to the next section, or the bottom controls cover the last line. |
| [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons) — Make the main action easy to find and tap. | Use a SwiftUI `Button` for **Stop**. Keep **Discard…** separate and less prominent. | **Stop** and **Discard…** look alike and are easy to tap by mistake. |
| [Writing](https://developer.apple.com/design/human-interface-guidelines/writing) — Use short, familiar words. Give a next step when needed. | **Record** and **Stop** name actions. **Saving…** describes progress. “Too loud. Move back a little.” explains what to do. | **Processing request** leaves people guessing whether the microphone is still on. |
| [Labels](https://developer.apple.com/design/human-interface-guidelines/labels) — Keep labels legible as Dynamic Type grows. | A long language name wraps or moves below **Language**. The full value stays readable. | The value ends in “…” or shrinks to fit one line. |
| [Color](https://developer.apple.com/design/human-interface-guidelines/color) — Maintain contrast and give meaning beyond color. | **Recording** and elapsed time remain readable in light and dark mode. | A red dot alone means the microphone is live. |
| [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) — Give controls useful names and a logical reading order. | With **Both** selected, VoiceOver names the action and playback order, such as “Play Reference, then You”. | VoiceOver reads “triangle” or skips the selected source. |

## Quick review

1. Pick one task. Try a successful run and one error, such as denied microphone access.
2. On a small iPhone simulator, try a long title in light and dark mode at default and maximum Dynamic Type. Check contrast with Accessibility Inspector, then enable Increase Contrast and repeat.
3. On an iPhone, try one-handed use and follow VoiceOver focus as controls change. For audio changes, listen through headphones and interrupt a recording.
4. Mark each check **pass**, **fail** or **untested**. Note device, appearance and text size. For failures, include steps, expected result and actual result. Flag missing device checks.

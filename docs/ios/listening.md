# Practicing on iPhone

Library opens with two buttons. **Record** starts the microphone and makes a free speech practice. **App audio** records another app through screen sharing, on iPhones that support it. **More** imports a clip from Files or Photos. You can also share one audio or video file to Ichido from those apps, then open Ichido. Choose a phrase in the clip and tap **Create practice**. The practice opens, ready to record.

In a practice, tap **Record**, speak and tap **Stop**. Each recording appears below the reference, newest first. Play it there, tap **Compare** to see it next to the reference, or open its details for the transcript and the charts.

| Library | Practice | Recording details | Compare |
| --- | --- | --- | --- |
| ![Two buttons under the list of practices](screenshots/library-first/library.png) | ![The reference above three recordings](screenshots/library-first/practice.png) | ![Reference and Recording 2 with Compare](screenshots/library-first/details.png) | ![The words of both clips](screenshots/library-first/compare.png) |

## What to check

| Action | Expected behavior |
| --- | --- |
| Allow the microphone for the first time. | Nothing records. The cue says “Microphone ready. Tap Record to start.” |
| Double-tap Record. | One recording starts and keeps going. |
| Leave the app or take a call while recording. | What was said is saved and marked **Stopped early**. |
| Tap the round button of an older recording, then its row. | The recording plays in the list and keeps playing in its details. |
| Open Compare from an older recording. | The same recording, voice and position continue. Back returns to that recording. |
| Tap Compare on a recording that is noisy, stopped early or has different words. | A short message gives the reason. Nothing opens, and no hidden word is shown. |
| Tap a word or a timing bar in Compare. | The player moves to that word. A paused player stays paused. **Compare “Friday”** plays only that word, the reference first. |
| Tap different phrases in Choose a phrase. | One checkmark and one selection move to the new phrase. Create practice saves only that phrase. |
| Tap **Create practice**, even twice. | The practice opens with its reference. Nothing plays or records, no question follows, and Library doesn’t offer the clip again. |
| Create a practice while the iPhone is full. | An error appears. The clip and the selection stay, so Create practice works again later. |
| Record app audio and switch to the other app. | The Dynamic Island and the Lock Screen say **Waiting for app audio**, then count the recorded sound. Neither names the app or shows what was said. |
| Tap **Stop** there, even twice. | Recording and sharing end once. Ichido opens at Choose a phrase with that clip, or says no audio was captured. |
| Turn off Live Activities for Ichido, or swipe the activity away. | Recording goes on, and **Stop** in Ichido works as before. |
| Go back from Choose a phrase before creating a practice. | Ichido asks whether to keep the full clip for 24 hours, and asks again before deleting it. |
| Use a narrow iPhone or large text. | **App audio** and **Record** move above each other before a word is cut off. |
| Delete one recording, then the practice. | The reference and the other recordings stay, and keep their numbers. The practice names how many recordings go with it. |

The pictures are simulator captures of the sample practices. [Open questions](open-questions.md) lists what still needs a real iPhone.

# Open questions

Use the [v1 PRD](product/prd.md) for scope and the [synthesis](research/synthesis.md) for background. The numbers below are proposed test targets. They have yet to be measured on iPhone. Move each answer to the [decision log](decisions.md).

## On a real iPhone, after Library first

The simulator has no real microphone, headphones, calls, speech recognition or sound from other apps. These checks are left:

1. **First sound.** Tap Record and speak at once. Is the first syllable whole? Does the phone tap you when recording starts, without that tap being heard in the recording?
2. **Double tap.** Double-tap Record, in Library and in a practice. It should start one recording and not stop it. Then check that a single quick Stop always works.
3. **Interruptions.** Take a call, then unplug or disconnect headphones, while recording. The sound so far should be kept as a recording that stopped early, and nothing should start again by itself.
4. **Permissions.** Allow and refuse the microphone on a new install, then change it in iPhone Settings and come back. Allowing it must not start a recording.
5. **App audio.** Refuse Apple's screen-sharing prompt once, then allow it and record a clip from another app. The microphone must stay off. Then try an app that blocks recording, stop sharing from Control Center, and leave a clip for a day.
   Then add **Record app audio** to Control Center and use it from another app: with Ichido closed, with it open, from a locked iPhone, twice in a row, and while Ichido records. Cancel the prompt and try again. Note whether the other app keeps playing.
   With the Live Activity: check that the time matches the clip, also after a pause in the other app. Tap Stop in the Island and on the locked iPhone, let one recording reach 90 seconds in the background, and close Ichido in the app switcher while it records. Repeat on an iPhone without an Island.
6. **Speech recognition.** Download a language, retry a missing transcript, then transcribe again in another language.
7. **Files and Photos.** Open a long clip from iCloud and a video from Photos.
8. **VoiceOver, Reduce Motion and Reduce Transparency.** Record, play and open an older recording, then step through a chart.
9. **Cutting a phrase.** Play a selection that ends right before another word, on the speaker and on Bluetooth headphones. Nothing of that word should be heard. Unplug the headphones while it plays and while dragging along it. It must stay silent on the speaker. In a 90 second clip, does anyone find the slower drag without a hint?
10. **Learners.** Six people try the five tasks in the last row of the table without help. Aim for five of six on each.

## With the first working build

### Can learners start from a clip without typing?

**What settles it.** Give learners a local clip with the line they want between two other sentences. Compare tapping a suggestion with trimming by hand. Measure time to hear the right line and start recording, boundary edits, lost sounds and requests for help. Repeat with a wrong transcript and with transcription unavailable. Check whether learners can still compare by ear and understand why sound feedback is missing. In a separate first-use task, start the timer when asked to bring a line in the form the learner already has. Record the starting source (local audio, local video, other app, no file), time to obtain the file, time from picker return to recording, and why each blocked attempt stopped. Count everyone assigned to the task in the two-minute result, including people who never opened the picker or switched to the sample. Record only observer timings and reason codes, not personal clips or production telemetry. If video-to-audio conversion is a recurring cause, prototype local video audio import before adding a Share sheet. Neither is committed for v1.

**On-device transcription.** Test English sentence suggestions and timestamps on the oldest candidate phone and a newer one, including first launch offline and missing language assets. Establish which devices can offer automatic suggestions, how much local storage they need and when manual trim is faster. Keep pronunciation checks independent of the transcription engine.

### Can learners use a second Take to make a choice?

**What settles it.** Observe adults practising their own work or study sentence with feedback off. Can they find a difficult part, practise it, return to the sentence and choose between two recordings without help? Compare with their usual method. Check what they choose to use on a later visit. Record observations with consent and keep the practice material on the device.

### Which limits fit real sentences?

**What settles it.** Test the [prototype limits](product/prd.md#appendix-a--design-and-engineering-cases) with names, numbers, slower speakers, natural pauses and imported clips. Track where a limit cuts off speech or forces retyping. Set the release limits after checking those cases and device performance.

## Before trusting the feedback

### 1. Which sounds can ZIPA judge reliably?

**Recommendation.** Enable corrections sound by sound. Prefer missing an occasional error to repeatedly correcting acceptable speech. Keep playback available even when a sound cannot be judged.

**What settles it.** Have two trained listeners independently label acceptable variants and errors in recordings from speakers whose voices were never used to set thresholds. Include deliberate substitutions, natural reductions and five repetitions of the same line. Break results down by sound and accent group.

- Aim for at least 80% of “try again” labels confirmed by listeners and fewer than 5% of acceptable sounds flagged.
- Require identical labels for identical audio under fixed settings. Aim for at least 85% agreement across repeats listeners judge unchanged.
- Before the final test, agree on sample sizes, minimum error detection and useful cue coverage, and maximum rates for false “good”, “not sure” and unassessed results. Use [the PRD measures](product/prd.md#appendix-b--pronunciation-research) on ordinary sentences as well as targeted contrasts. Test silence, wrong sentences, missed words and clipped audio. Never award credit for missing speech.

**Proposed evaluation plan.** Use a separate pilot of about 60 Takes to estimate issue prevalence, calibrate the rubric and choose a minimum useful-cue coverage before evaluating held-out speakers. Use 50% as a candidate, not a result or fixed threshold. Start planning for about 300 ordinary held-out Takes from at least 30 adults across at least three first-language groups; increase the sample if there are too few listener-confirmed issues or too little data by group, sound or mic. Two trained listeners label independently without app output. A third resolves disagreements. Define actionability with a cue rubric and confirm in learner testing; do not count generic or mismatched cues. Report precision, false flags, repeat agreement and coverage separately, with denominators and uncertainty that accounts for repeated Takes per person. Keep targeted sound tests separate from ordinary-Take coverage. Public release still requires useful coverage after failing checks are disabled.

### 2. Where can we get commercially usable recordings beyond SpeechOcean762?

**Recommendation.** Commission a small adult English set outside the app, starting with several first-language groups in the launch markets. Include US, UK and other clear English varieties. Never collect customer Takes.

**What settles it.** Obtain written rights for commercial calibration and evaluation, independent sound labels and repeated phrases on different microphones. Check that each group has both acceptable and mistaken examples for each sound we intend to judge. Seek a separate corpus licence if gaps remain.

### 3. Which local model can predict unfamiliar words, and when should it say “not sure”?

**Recommendation.** Try a small model such as [Leokani](https://huggingface.co/milliwattlabs/leokani-g2p) alongside the dictionary. Let the learner choose a pronunciation if several are plausible. Leave unresolved names at “not sure”.

**What settles it.** Check the model and dictionary licences. Compare predictions mapped to ZIPA sounds against owner-confirmed names, brands, acronyms and sentences containing words like *read*. Compare false corrections and coverage with dictionary lookup alone. Keep the predictor only where it adds correct coverage without increasing false corrections.

### 4. Which microphone routes and pitch comparisons are reliable?

**Recommendation.** Start with the iPhone mic and YIN pitch tracking. Offer Bluetooth input with a visible route choice. Suppress unsupported comparisons for noisy, narrowband or mismatched clips.

**What settles it.** Record the same lines with the phone mic, AirPods and a narrowband headset. Switch inputs and interrupt recording. Check first and last consonants, especially *s*, *sh* and *th*. Compare labels with listener judgements and the targets above. Test rises, falls and pauses across different voices and speeds. Hide cues listeners cannot confirm.

## Before launch

### 5. What are the minimum iPhone and iOS version, and how large can the install be?

**Recommendation.** Start testing on iPhone 12 with iOS 17. Bundle the English model if possible so the first Take works offline. Budget about 71 MB for ZIPA weights alone. Measure the full app before setting a size limit.

**What settles it.** Compare the oldest candidate phone with a newer one. Measure download and installed sizes, cold start, peak memory, battery and heat across 15 consecutive ten-second Takes. Target under one second from stop to Review for 95% of warm runs. Test a fresh install in airplane mode through history and deletion. Use those results to set the device floor and make the final size call.

### 6. Are installed iPhone examples good enough?

**Recommendation.** Prefer the best installed voice for each accent. Keep a plain explanation of how to improve voice quality in Settings.

**What settles it.** Have learners and an English coach listen blind to default, enhanced and premium voices on names, questions, reductions and work phrases. Check misread words, stress and whether learners can imitate a line. Only if failures block practice, compare a licence-cleared Kokoro build on the oldest phone for quality, speed and memory.

### 7. Should a Japanese interface ship with the first English release?

**Recommendation.** Launch in English in the US and Canada. Test a Japanese version of the core flows and hand-written coaching early. Prioritise it before actively promoting Ichido in Japan.

**What settles it.** Give Japanese learners equivalent tasks in both versions. Observe who can finish a second Take unaided and explain the cue in their own words. Bring localization forward if English instructions repeatedly block either task and a Japanese reviewer can check every tip. Otherwise defer it.

## After launch

### Can a learner bring in a line playing in another app?

**Later experiment.** Tap **Record Device**, approve capture, switch apps, play an authorised clip, stop and return to Ichido. Can the learner hear the line, select a sentence or trim it, then start a Take faster than with a local file?

Check platform rules and source permission before testing. Use owned fixtures on a real phone. Verify that permitted audio arrives with the microphone off, recording is obvious and easy to stop, and no screen images or unrelated material remain. If capture is restricted, silent or cancelled, offer local import. Public v1 can ship without this experiment.

### 8. Tip jar or one-time unlock?

**Recommendation.** Start with a tip jar unless repeat users identify an extra feature worth buying once. Keep the current practice and replay flows free.

**What settles it.** Show returning testers a concrete optional feature and a one-time price alongside the tip option. Ask which they would choose and why. The final choice and price are the owner’s call. Subscription benchmarks cannot answer this.

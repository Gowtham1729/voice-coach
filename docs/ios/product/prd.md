# Ichido for iPhone

**Product requirements · v1 · 13 December 2026**

Ichido helps adults practise a line they heard without typing it. They can also write their own. The first audience is English speakers in the US and Canada preparing for a meeting, interview or class.

> In a training clip you hear “Could we move the review to Friday?” Tap that sentence to hear it on its own. Say it, then listen to the speaker and yourself in turn. Practise *the review* and say the whole question again. Hear those two words in both attempts. Which version would you use in the meeting?

**The test of v1 is a useful second attempt.** A learner can hear the same words in both recordings without searching through the audio. They can explain what they tried and choose which recording they prefer, even without a correction.

## Release scope

**First internal build.** Import local audio, trim one line by hand and preview it. Record twice without typing. Compare the line with a Take, then compare both Takes. Reopen and delete the Practice. Keep text entry. Do not require selecting or replaying a phrase within a saved Take in this build. Test sentence detection and sound feedback in parallel.

**Public v1.** All four flows and reliable [pronunciation feedback](#what-feedback-means) are required. Keep the build internal until [listener tests](#appendix-c--release-checks) confirm that the feedback is accurate, consistent and useful on everyday sentences.

Ichido is a free iPhone app built in SwiftUI. English practice works offline from first launch. Ichido stores and processes personal material on the phone. No accounts, servers, analytics, ads, payments, sync or export.

Defer multi-sentence scripts, courses, conversation, streaks, scheduled drills, dashboards, video import, extra practice languages and Android. Never grade an accent, predict an exam result or give a percentage score.

## Four flows

**Home** leads with **Use a clip**. It also offers **Try a sample**, **Write a sentence** and recent Practices. See the [screen and state specification](#appendix-e--screens-and-states) for the design handoff. A **Practice** holds one sentence and an optional spoken **Reference**. A **Take** is the learner’s recording of that sentence or part of it. Keep listening, recording and **Review** on one screen. Adding the first confirmed words to an audio-only Practice keeps it and its Takes. Changing confirmed words after saving a Take creates a new Practice, leaving the original intact. A clip-based Practice may reuse its Reference if the learner confirms the audio still matches; never copy Takes. For a different sentence, start without the old Reference.

### 1. Choose one sentence

**Use a clip**

**Try a sample** opens one short bundled recording with documented reuse rights, preset boundaries and confirmed words. The learner can hear it and reach the same Practice screen offline, without a file or speech model.

1. Import a local audio file the learner owns or has permission to use. Offer playback and trimming as soon as it opens, while Ichido offers on-device transcription when supported and ready. Manual trim and whole-line practice never wait for transcription.
2. Show detected sentences in order. Tap one to select it and hear exactly what will be kept. Adjust the start or end if needed and replay the selection. Show the words for that excerpt. Edit them only if they are wrong.
3. Tap **Practise** to confirm the excerpt and its words. The excerpt becomes the Reference and the words become the target. Save only that line. Skip naming and filing.

If detection is slow, unavailable or wrong, **Practise by ear** saves just the selected audio. The learner can record and compare the whole line immediately. Wait for confirmed words before offering word selection or pronunciation feedback. Show **Practise by ear** in place of the sentence with Reference playback and **Add words**. Offer typing or pasting, or retry transcription if a supported local model is already available. Do not download anything automatically. A missing language asset only disables automatic suggestions; offer a separate optional download on a connection and keep all manual actions usable.

**Write a sentence**

Type, paste or try an editable sample. From a longer paste, choose one sentence. Keep the paste until confirmation or cancellation. Save the confirmed line exactly as written. Optionally record or import a matching Reference and preview it before saving.

For both paths, show limits before saving and never truncate. **Listen** plays the Reference when present. **Hear an example** reads confirmed words with an installed US or UK English voice, starting with US where available. Neither voice defines correct pronunciation. **Record** works even if no voice is installed. Playback and recording always start with a user action.

### 2. Record a Take

Ask for microphone access on the first recording action. Stop playback, show the active microphone and signal when it is live. Show elapsed time and the limit. Keep the target words fixed until the learner taps **Stop**.

Save the audio before analysis. As soon as it is saved, offer **Play** and **Record again**. A late Review belongs to its own Take. It cannot switch the selection, interrupt playback or reveal hidden words.

### 3. Listen, change one thing and try again

1. Play the Take. **Compare with reference** plays the Reference, when present, then the learner’s Take. Tap any word to hear it in context and see available sound details. Every word stays selectable, even without feedback.
2. Select a word or a short phrase. Loop it, hear an example or choose **Record this part**. **Back to sentence** restores the full Take and keeps the chosen words in focus.
3. Record the sentence again. In the first internal build and in audio-only mode, **Before and now** plays the previous and current complete Takes in full. In public v1 with a selection, it plays the same chosen words from both Takes. Keep the selection until the learner changes it, clears it or leaves. A new suggestion never moves it.

Label each clip. Both comparisons follow the selected words. If timing is uncertain, play the surrounding phrase or the whole line and say which. Widen both sides of a comparison to cover the same words. Clearing the selection restores whole recordings.

### 4. Come back and speak from memory

Reopen a Practice from Home. If it has text, **Hide words** removes the sentence, suggestions and other clues, including VoiceOver text. **Show words** restores them at any time. Completing a recall Take reveals the sentence for Review.

History compares the first and latest complete sentence Takes in one action. The learner can choose another earlier Take. Save phrase Takes separately within the Practice. Never substitute one for a full sentence. Allow deletion of a Take, the Reference or the whole Practice.

Support VoiceOver and large text throughout. Provide buttons for adjusting clip boundaries, selecting words, comparing and deleting. Never rely on colour, gestures or a graph alone.

## What feedback means

Transcription suggests words and timings. Never use recognition confidence, a transcript mismatch or similarity to the Reference to judge pronunciation.

Lead with one supported, actionable cue likely to affect understanding. Show at most one additional supported highlight. Link each judgement to replay. Accept clear English variants and natural reductions. Assess a phrase Take only against the selected words.

| Result | When to show it | What the learner gets |
|---|---|---|
| **Try again** | Audio and timing are clear. Both [sound checks](#appendix-b--pronunciation-research) support the same alternative over every accepted reading. | Replay and one reviewed, hand-written cue for the intended sound. Never generate tips or claim to know how the learner moved their mouth. |
| **Good** | The recording clearly supports an accepted sound. A whole word requires evidence for every sound in one accepted reading. | Replay of the word. |
| **Not sure** | The target is ambiguous, a word may be missing, the mic obscures a sound or the checks disagree. | Explain the uncertainty and offer a useful action, such as replaying nearby words or switching microphones. |

Leave untested sounds unmarked. The absence of a correction never means “all clear”. For silence, a different sentence or an incomplete Take, offer another recording without judgements. If analysis fails, explain why feedback is missing. Keep **Play** and **Record again** available for saved audio.

**Rhythm and intonation** are experimental, in a separate Reference comparison only. They are not required for the internal build or public release. Describe audible pauses and relative pitch changes where both clips match and the comparison has passed listener checks. Different emphasis is a choice. It never changes sound labels.

---

## Appendix A · Design and engineering cases

**First internal build walkthrough.** In airplane mode, open the bundled sample. Then import a local three-line audio clip, trim its middle line by ear and preview it. Record twice, hear the complete Takes back to back, reopen and delete. Separately test an unavailable file and an interrupted Take.

**Public v1 walkthrough.** Import a three-sentence clip with the opening question in the middle. Tap the question, check that “Could” and “Friday” are intact and start without typing. Record once and compare with the Reference. Record *the review* twice, then the whole question again. History holds two sentence Takes and two phrase Takes. **Before and now** plays *the review* from sentence Takes 1 and 2. After sentence Take 3, it plays 2 and 3. History compares 1 and 3.

**Starting limits for the prototype** are 30 written words, 30 seconds per sentence or Reference, and 15 seconds for a selection of one to four consecutive words. Apply the Reference limit to the chosen excerpt. Selecting the whole line always records a sentence Take. Test the limits with natural pauses and slower speakers before fixing them for release.

| Case | Required behaviour |
|---|---|
| Selection changes during transcription | Preserve manual boundaries and edits. Discard stale suggestions. Check the words against the final range and measure timings from its start. Never save neighbouring sentences. |
| No reliable transcript | Offer **Practise by ear**. Save the excerpt and Takes, identify the Practice by date and allow playback on return. Let the learner confirm words later in the same Practice. Never silently attach a late transcript. |
| Changing confirmed words | Adding first confirmed words preserves the Practice. Edit existing words in place only before a Take is saved. After that, confirm creation of a new Practice without Takes. Reuse the clip Reference only after confirming it still matches. Keep the original untouched. |
| Import fails or is cancelled | Explain unavailable files and offer another clip or text entry. Remove temporary copies on cancellation, failure or save. Clean up abandoned files on relaunch. Leave the source untouched. |
| “Dr. Lee, can we review Q3 before the budget review?” | Keep the abbreviation intact. Each occurrence of *review* has its own position. Tapping *Q3* covers all of “Q three”. Preserve spelling when a name or number has no reliable reading. |
| Permission denied or mic unavailable | Offer Settings or retry as appropriate. Keep editing and listening available. Show the actual input once live. Offer the phone mic when available. |
| Call, app backgrounding, input change or time limit | Stop capture. Keep usable audio marked incomplete, available to play or delete. Recheck the input before retrying. Never restart the mic automatically. |
| Partial match or poor audio | Withhold judgements for affected words. If the line cannot be reliably identified, withhold all. Keep intelligible audio. If there is no usable audio, explain why and offer another recording. |
| Mixed evidence for a word | First require a reliable target and word boundary. Then show **Try again** for a confirmed issue, otherwise **Not sure** for conflicting evidence, otherwise **Good** only for a fully supported reading. Leave partial coverage unmarked at word level. |
| Comparing Takes | Skip incomplete, silent and known mismatched recordings. With fewer than two eligible Takes, offer single playback. Pending or unavailable analysis alone never blocks whole-clip comparison. |
| Reference unavailable, cancelled or replaced | Offer another local file or recording. Keep the old clip until the new copy saves. Discard temporary files. Removing a Reference clears only its copy and comparisons. A mismatched clip allows full playback only. |
| Storage full or write interrupted | Keep prior saves intact. Tell the learner what was saved, allow retry where possible and never show an unsaved Take as saved. Recover or clean up partial writes on relaunch. |
| Delete during playback or analysis | Stop affected playback. Delete a Take with its Review. Confirm before deleting a Practice and all its files. Ignore late results for removed items. Leave the original imported file untouched. |

**Technical design.** Specify the state transitions above, including cancellation. Tie each Review to its Take, any confirmed text and word positions, language, input quality and analysis version. Tie comparisons to the exact Reference revision. Replacing it leaves sound results intact. Add a Swift Testing target with the first storage implementation. Test save, delete, save-before-analysis, relaunch recovery, migration and out-of-order results. Keep pronunciation accuracy in the separate listener evaluation. Choose the storage format and model runtime after phone tests. Upgrades must preserve saved audio and Review history.

**Later experiment.** [Record Device](../open-questions.md#can-a-learner-bring-in-a-line-playing-in-another-app) would let a learner switch apps, play an authorised clip, stop capture and return to the same sentence picker. Local file import covers v1. Cross-app recording is outside the release criteria.

## Appendix B · Pronunciation research

**First prove that replay lands on the right words.** Compare the selected audio with listener-marked boundaries. Count missing first or last sounds, wrong occurrences and fallbacks to wider clips. Report results separately for words listeners found difficult to understand. A reliable timestamp alone says nothing about pronunciation.

1. **Map written to spoken English.** Start with [CMUdict](https://github.com/cmusphinx/cmudict), accepted variants and weak forms. Test both readings of *read*, connected speech and unfamiliar names. A predicted reading can help locate a word without justifying a correction. Keep these rules, sound mappings, thresholds and tips behind a language boundary. Spanish comes next.
2. **Test the agreed model.** Run standard [ZIPA Small CR-CTC 500k INT8](https://huggingface.co/anyspeech/zipa-small-crctc-500k) locally. Check the phone’s output against a known result on the same licensed test files. Verify sound probabilities over time, token mapping and timing. First, align expected sounds, allowing omissions and additions, and compare all accepted readings with alternatives. Then check what the model hears without the text. Both passes can share [dictionary bias](https://aclanthology.org/2025.acl-long.961.pdf). Neither a transcript nor a Reference is required.
3. **Decide which checks earn a label.** Compare the two checks together and separately against trained listeners. Start with contrasts such as *light/right* and *vest/west*. Include valid reductions, different lines, silence, noise and clipped endings. Test phrase and sentence Takes separately. Keep a check off wherever evidence is insufficient.

Use [SpeechOcean762](https://www.openslr.org/101/) for initial calibration. Its speakers share one first language. Obtain separate rights-cleared adult recordings across first languages and English varieties. Never collect customer Takes. Use two independent trained listeners and speakers excluded from tuning. Agree in advance how to resolve listener disagreements.

**Proposed targets, still unmeasured on iPhone** ([open questions 1–4](../open-questions.md#before-trusting-the-feedback))

| Measure | Starting target |
|---|---|
| Corrections confirmed by listeners ÷ all **Try again** labels | At least 80% |
| Acceptable sounds flagged ÷ all listener-accepted sounds | Under 5% |
| Same label on repeat pairs listeners judged unchanged | At least 85% across five real readings per line |
| Identical input, settings and engine version | Identical labels every run |

Define useful-cue coverage as the share of Takes with a listener-confirmed issue affecting intelligibility that receive at least one correct, actionable cue. Count each eligible Take once; report abstentions and counts. Before the final evaluation, lock coverage, minimum sample sizes and limits for missed errors, false **Good** labels and unanswered checks. The [evaluation plan](../open-questions.md#before-trusting-the-feedback) records proposed starting numbers, not validated release thresholds. On ordinary work and study sentences chosen without planting errors, measure how often a Take with a real issue receives a useful cue. Report counts and uncertainty by sound, speaker group and microphone. If a check fails for one group on a given input, disable it for everyone on that input. Never infer a learner’s accent to choose a rule.

## Appendix C · Release checks

Record the build, device, OS, enabled features, results and unresolved failures. Keep automated results, phone tests and learner observations separate. Hold publication for data loss, a privacy failure, an unusable core flow or an unverified claim.

| Evidence | What must be shown |
|---|---|
| **Clips** | With a local file, pick a detected sentence and complete the walkthrough without opening the keyboard. Verify the saved excerpt matches the preview after relaunch. Try an incorrect transcript, a clipped word, late results and manual trim without transcription. Check cancellation and disposal of the unused audio. |
| **Practice** | From a fresh install in airplane mode, practise the bundled clip without a speech model, then practise a local clip and a personal written line, relaunch, recall, compare and delete. Repeat with VoiceOver and large text. Exercise a missing voice and an unavailable [cloud-only file](https://developer.apple.com/documentation/technotes/tn3150-getting-ready-for-data-less-files). |
| **Value** | Observe adults rehearse their own line using Ichido and their usual method. Alternate the order. With consent, time the steps from choosing a clip to hearing the intended line and starting the first Take. Note help needed, edits and whether learners can find the same words, explain a change and choose a Take. Include a trial without a cue and a later return. Keep their words and audio on the phone. |
| **Speech** | Publish only when the enabled sound checks meet the agreed [accuracy, repeatability and coverage criteria](#appendix-b--pronunciation-research). After disabling any unreliable checks, measure coverage again on ordinary sentences. If too few real issues receive useful feedback, delay release. Validate timing and relative pitch separately. |
| **Devices** | Test iPhone 12 and a newer phone before setting the [device and iOS minimums](../open-questions.md#before-launch). Try the phone mic, AirPods, a narrowband headset, input changes and interruptions. Measure install size, cold start, peak memory, heat and battery across 15 consecutive ten-second Takes. In a separate timing test, aim for usable Review within one second of Stop on 95% of warm runs. Time actual word playback readiness and feedback separately. |
| **Privacy** | Check connected traffic as well as offline operation. Protect text, recordings, imported copies, Reviews, caches and temporary files. Check backups, restores, logs and crash reports with identifiable test data. Reapply [backup exclusion](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup) after writes. Apple treats it as advisory. Block release on leakage and explain that losing the phone may mean losing practice history. |
| **Distribution** | Verify rights and credits for the exact model, code, data, voices and tips. Test the signed candidate via TestFlight. Match screenshots, support details, microphone explanation, in-app privacy policy and [App Privacy answers](https://developer.apple.com/app-store/app-privacy-details/) to that build. Give reviewers the opening example and offline steps. Check [App Review guidelines](https://developer.apple.com/app-store/review/guidelines/) before [submission](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app/). Verify the released version and storefronts after publication. |

## Appendix D · Sources and draft review

The Mac app’s [sentence suggestions and trim tests](https://github.com/Gowtham1729/voice-coach/pull/109) cover split points, adjustments and saved excerpts. Use these cases to test the phone experience. The [Mac capture flow](https://github.com/Gowtham1729/voice-coach/pull/108) is a separate precedent. Neither establishes iPhone capture support or pronunciation accuracy.

The [brief](brief.md) sets direction. The [decision log](../decisions.md) records scope changes. All four drafts draw on the same [research synthesis](../research/synthesis.md). Their agreement adds no new learner evidence. Each name links to the version reviewed.

| Draft | Kept | Issue resolved |
|---|---|---|
| [#2](https://github.com/Gowtham1729/ichido/pull/2) · [Gemini](https://github.com/Gowtham1729/ichido/blob/68216cee99d6b7128843d1076a81fb024cc30257/docs/product/gemini-prd.md) | Recording states and mapping written words to speech | Script sets and a difficult-word library expand the first release. Export conflicts with local-only practice. |
| [#3](https://github.com/Gowtham1729/ichido/pull/3) · [ChatGPT](https://github.com/Gowtham1729/ichido/blob/a0c2b5f303c158d3bfbf4352cfedf969a6d75647/docs/product/chatgpt-prd.md) | Save before analysis, handle late results and test with learners | Comparing first and latest by default can hide the effect of the last retry. Use the previous Take during practice and the first in history. |
| [#4](https://github.com/Gowtham1729/ichido/pull/4) · [Claude](https://github.com/Gowtham1729/ichido/blob/3ae9057ceeae05803836c7d4bbc6453b2cee6c7d/docs/product/prd.md) | Keep the learner’s chosen words across Takes and widen uncertain clips | Its Mac experiment cannot settle the iPhone feedback rules. Keep the second check and validate each label. |
| [#5](https://github.com/Gowtham1729/ichido/pull/5) · [Grok](https://github.com/Gowtham1729/ichido/blob/6d6a3f41032ae5899d92de1b1446c820b86d9c75/docs/product/grok-prd.md) | Separate manual practice, word timing and sound checks | One supported sound cannot establish a whole word. Leaving phrase practice must not erase recordings. |

**How to read the [Mac experiment](https://github.com/Gowtham1729/ichido/blob/3ae9057ceeae05803836c7d4bbc6453b2cee6c7d/docs/research/lab-1-typed-text-check.md).** At a threshold selected after seeing results, 35 of 115 Takes received a hint. Of those hints, 20 pointed to a clear problem, seven to a smaller one and eight to a word rated fully acceptable. The method found 20 of 113 clear problem words. The [script](https://github.com/Gowtham1729/ichido/blob/3ae9057ceeae05803836c7d4bbc6453b2cee6c7d/docs/research/lab-1-typed-text-check.py) uses cached 16-bit Mac output, an age cutoff of 16 and dictionary-covered lines. The sample represents one first language. Use these results to design tests. They do not establish release accuracy.

---

## Appendix E · Screens and states

The first internal build proves the clip-to-practice loop. Public v1 adds reliable word-based features and remains subject to the listener-tested release gate.

### 1. Home

**Normal:** Lead with Use a clip. Offer Try a sample and Write a sentence without an introductory tour. Recent Practices show the first few confirmed words or, for audio-only material, a date. Tapping a row opens Practice. No naming step is required.

**Empty and offline:** Same actions with no history. Try a sample opens a bundled recording, with preset selection and text; it needs no picker, download, sign-in or microphone permission to preview. Nothing auto-plays. Ship a short original or rights-cleared recording with its source and licence documented.

### 2. Choose a source

**Import:** Use the system Files audio picker. Keep the app state when the picker is cancelled. Copy only the confirmed excerpt into permanent storage; clean temporary copies when done. Leave original files untouched.

**Unavailable / error:** If a cloud-only item can't load offline, say so and offer another file or Try a sample. If audio is unreadable, unsupported, empty or unavailable, explain the issue and preserve the picker entry point. Local video and Share sheet intake are later candidates, not requirements.

### 3. Choose and preview a line

**Manual first:** Show playable audio immediately when ready. Set start and end, preview just the range, and offer time controls that work without precision gestures. Do not truncate silently. Show why a range can't be saved (empty or over the limit), and let the learner adjust it.

**Suggestions:** When a supported local speech engine is ready, show detected lines in order. Tap to select, preview and refine the boundaries. Offer optional text correction. Late analysis can't move manually chosen boundaries or replace edits. Confirm only the selected excerpt and its words; do not save neighbouring sentences.

**Missing speech model / wrong transcript:** Keep trim and preview available and offer Practise by ear. Save the excerpt without words. Whole-line recording and comparison still work offline. Let the learner confirm words later without silently attaching a delayed result.

**Written alternative:** Type, paste or choose the editable example. If the paste has multiple sentences, choose one before confirming. Preview an optional matching Reference. Cancel keeps any existing Practice unchanged. If confirmed words change after a Take is saved, create a new Practice without copying Takes. For a corrected transcript of the same clip, let the learner preview and reuse the Reference; don't require another import. Leave the original intact.

### 4. Practice and record

**Ready:** Show the confirmed words and a labelled Reference playback control when present. Without confirmed words, show Practise by ear, Reference playback and Add words. Explain that sound feedback needs the words; hide Hear an example and word tools. Add words opens typing/paste or an optional retry with the installed speech model. Confirming words keeps the current Practice and Takes. Analyse earlier Takes only on request. Offer Record immediately. Installed text-to-speech is optional for written text and distinct from the Reference; lack of a voice never blocks recording.

**First microphone permission:** Ask only after Record. If denied, offer Settings or retry when appropriate and keep preview, history and editing available. If no input is available, explain rather than pretending to record.

**Recording:** Stop other playback. Clearly indicate recording, show the active microphone, elapsed time and limit, and keep the target fixed. Stop on interruption, backgrounding, route change or the time limit; retain usable interrupted audio as incomplete and do not resume automatically.

**Saving:** Save audio before analysis. Show Play and Record again as soon as saved. If a write fails, keep prior saves, describe the failure and offer retry when possible. Never mark an unsaved Take as saved.

### 5. Listen and compare

**First Take:** Play the Take, or hear Reference then Take. Record again in the same Practice. After two complete Takes, Before and now plays the previous and current complete Takes in full for the internal build or an audio-only Practice. In public v1 with a selection it plays the same words across both Takes. Label both excerpts. Without a Reference, omit only that comparison. With fewer than two eligible Takes, keep single playback available.

**Word and phrase tools (public v1):** With confirmed words, select a word or short phrase, play it in context, and record a separate phrase Take. Return to the full sentence with the same focus. Where timing is uncertain, widen both excerpts to the same phrase or use labelled whole-line playback. The internal build and audio-only mode use whole recordings; neither promises selection within a saved Take.

**Feedback states:** Pending, unavailable or uncertain sound analysis never blocks listening. Show one leading actionable cue, plus at most one additional supported highlight, each linked to audio. Abstain where evidence is missing; recognition mismatch alone says nothing about pronunciation. Late analysis belongs to its own Take, cannot interrupt playback and cannot change the focus. Experimental rhythm and intonation only belong in Reference comparison when separately validated.

### 6. History, recall and deletion

**Return:** Open a saved Practice from Home and restore its available Reference and Takes. Compare first and latest complete sentence Takes or choose an earlier one. Keep short phrase Takes distinct. Exclude incomplete or mismatched recordings from automatic comparisons; allow playback or deletion of usable incomplete clips.

**Recall:** Where words exist, Hide words removes all textual and spoken accessibility clues until the user shows them or finishes a recall Take. An audio-only Practice does not need a Hide words control. A late result must not reveal hidden words.

**Delete:** Confirm deletion of an entire Practice; delete its local copies and Takes, not the original file. Removing a Take or Reference affects only the selected material. Stop its playback and discard late results. Restore focus to a useful control or the Home empty state.

#### 7. Settings and About

Show the privacy policy, credits and licences, and explain that the example voice is a listening aid, not a pronunciation standard. Offer installed US/UK example voices and the available microphone route. If a preference is unavailable, keep the current route or offer the phone mic; confirm the actual route when recording begins. Do not prompt for recording permission or download a voice just by opening Settings. Keep the sample and information available offline.

### Check before design sign-off

- Walk through first launch in airplane mode: sample, preview, permission, two Takes, comparison, reopen and delete. Repeat without a speech model.
- Repeat with a personal local file: manual trim, suggestion if available, bad transcript, cancellation, unavailable cloud file, and no microphone permission.
- Verify controls in VoiceOver and large text, from clip boundaries through return and deletion. Distinguish source, previous and current audio without colour or a graph.
- Keep user audio, transcript and derived data on the phone. Speaker- and device-level pronunciation validation is separate; do not infer it from a successful recording loop.

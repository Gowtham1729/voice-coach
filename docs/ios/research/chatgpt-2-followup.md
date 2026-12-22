# Ichido follow-up research: pronunciation scoring, on-device architecture, data, references and pricing

**Source reconstruction note.** I cannot recover the literal citation graph from the earlier Deep Research session: the exported `cite` IDs are not present in the retrievable conversation state, and the prior session’s internal source metadata is not exposed to me now. I therefore cannot truthfully claim that the list below is byte-for-byte “every URL that appeared in the original report”. I have instead re-identified the primary and supporting sources that can be matched to the subjects and claims in that report, plus the new sources used for this update. I have **not** invented missing links. In particular, any individual Reddit/X posts or third-party review pages that may have been used only through lost citation IDs are **unrecoverable from this session**. Tracking parameters have been removed.

1. [ELSA Speak — US App Store](https://apps.apple.com/us/app/elsa-speak-english-learning/id1083804886)
2. [ELSA Speak — Canadian App Store](https://apps.apple.com/ca/app/elsa-speak-english-learning/id1083804886)
3. [Speak — US App Store](https://apps.apple.com/us/app/speak-language-learning/id1286609883)
4. [Praktika — US App Store](https://apps.apple.com/us/app/praktika-ai-language-tutor/id1624701477)
5. [BoldVoice — US App Store](https://apps.apple.com/us/app/boldvoice-accent-training/id1567841142)
6. [BoldVoice — Canadian App Store](https://apps.apple.com/ca/app/boldvoice-accent-training/id1567841142)
7. [Loora — US App Store](https://apps.apple.com/us/app/speak-english-with-loora-ai/id1552708303)
8. [Duolingo — US App Store](https://apps.apple.com/us/app/duolingo-learn-languages/id570060128)
9. [Babbel — US App Store](https://apps.apple.com/us/app/babbel-language-learning/id829587759)
10. [Busuu — US App Store](https://apps.apple.com/us/app/busuu-language-learning-app/id379968583)
11. [Pimsleur — US App Store](https://apps.apple.com/us/app/pimsleur-language-learning/id1405735469)
12. [Talkpal — US App Store](https://apps.apple.com/us/app/talkpal-ai-language-learning/id6468219825)
13. [Articulate — US App Store](https://apps.apple.com/us/app/articulate-ai-pronunciation/id6753924420)
14. [Articulate — Canadian App Store](https://apps.apple.com/ca/app/articulate-ai-pronunciation/id6753924420)
15. [SpeakPhonic — US App Store](https://apps.apple.com/us/app/speakphonic-ai-pronunciation/id6745545045)
16. [Say Aloud — US App Store](https://apps.apple.com/us/app/say-aloud-pronunciation/id6760933074)
17. [ZIPA paper — ACL 2025](https://aclanthology.org/2025.acl-long.961/)
18. [ZIPA paper PDF](https://aclanthology.org/2025.acl-long.961.pdf)
19. [ZIPA GitHub repository](https://github.com/lingjzhu/zipa)
20. [ZIPA Small CR-CTC 500k — Hugging Face](https://huggingface.co/anyspeech/zipa-small-crctc-500k)
21. [ZIPA Small CR-CTC 500k — file tree](https://huggingface.co/anyspeech/zipa-small-crctc-500k/tree/main)
22. [ZIPA Small noisy-student model](https://huggingface.co/anyspeech/zipa-small-crctc-ns-700k)
23. [sherpa-onnx ZIPA documentation](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/offline-ctc/icefall/zipa.html)
24. [sherpa-onnx iOS documentation](https://k2-fsa.github.io/sherpa/onnx/ios/index.html)
25. [Build sherpa-onnx for iOS](https://k2-fsa.github.io/sherpa/onnx/ios/build-sherpa-onnx-swift.html)
26. [sherpa-onnx repository](https://github.com/k2-fsa/sherpa-onnx)
27. [sherpa-onnx forced alignment](https://k2-fsa.github.io/sherpa/onnx/forced-alignment/index.html)
28. [Apple SpeechTranscriber documentation](https://developer.apple.com/documentation/speech/speechtranscriber)
29. [Apple SpeechAnalyzer / SpeechTranscriber WWDC25 session](https://developer.apple.com/videos/play/wwdc2025/277/)
30. [Apple Speech AssetInventory documentation](https://developer.apple.com/documentation/speech/assetinventory)
31. [Apple Developer Forums: SpeechTranscriber device support](https://developer.apple.com/forums/thread/802863)
32. [Apple AVSpeechSynthesizer](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer)
33. [Apple AVSpeechSynthesisVoiceQuality](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoicequality)
34. [Apple Personal Voice WWDC23](https://developer.apple.com/videos/play/wwdc2023/10033/)
35. [Apple Personal Voice support article](https://support.apple.com/en-ca/104993)
36. [Apple iOS 26/iPadOS 26 software licence](https://www.apple.com/legal/sla/docs/iOS26_iPadOS26.pdf)
37. [WhisperKit benchmark methodology](https://github.com/argmaxinc/WhisperKit/blob/main/BENCHMARKS.md)
38. [WhisperKit benchmark data](https://huggingface.co/spaces/argmaxinc/whisperkit-benchmarks/blob/main/dashboard_data/performance_data.json)
39. [Original GOP paper — Witt & Young](https://www.sciencedirect.com/science/article/pii/S0167639399000448)
40. [Context-aware GOP — Interspeech 2020](https://www.isca-archive.org/interspeech_2020/shi20g_interspeech.html)
41. [wav2vec2 MDD on L2-ARCTIC — Interspeech 2021](https://www.isca-archive.org/interspeech_2021/xu21k_interspeech.html)
42. [Pseudo-labelled wav2vec2 MDD — Interspeech 2022](https://www.isca-archive.org/interspeech_2022/yang22v_interspeech.html)
43. [Alignment-free CTC MDD — Interspeech 2024 PDF](https://www.isca-archive.org/interspeech_2024/cao24b_interspeech.pdf)
44. [Phonological GOP — Interspeech 2025](https://www.isca-archive.org/interspeech_2025/parikh25_interspeech.html)
45. [Logit-based GOP — Interspeech 2025 PDF](https://www.isca-archive.org/interspeech_2025/parikh25b_interspeech.pdf)
46. [CROTTC-IF MDD — Interspeech 2026](https://www.isca-archive.org/interspeech_2026/geng26_interspeech.html)
47. [Lightweight pronunciation assessment with speech-token surprisal — Interspeech 2026](https://www.isca-archive.org/interspeech_2026/sara26_interspeech.html)
48. [ALFreeD teacher-reference/DTW assessment — Interspeech 2026](https://www.isca-archive.org/interspeech_2026/sirigiraju26_interspeech.html)
49. [OpenPronounce wav2vec2-base-phones-en](https://huggingface.co/OpenPronounce/wav2vec2-base-phones-en)
50. [SpeechOcean762 — OpenSLR](https://www.openslr.org/101/)
51. [SpeechOcean762 paper — Interspeech 2021](https://www.isca-archive.org/interspeech_2021/zhang21x_interspeech.html)
52. [L2-ARCTIC official corpus page](https://psi.engr.tamu.edu/l2-arctic-corpus/)
53. [L2-ARCTIC documentation](https://psi.engr.tamu.edu/l2-arctic-corpus-docs/)
54. [Speak & Improve Corpus 2025](https://researchdatasets.cambridge.org/datasets/speak-and-improve-corpus-2025)
55. [CMU Pronouncing Dictionary](https://github.com/cmusphinx/cmudict)
56. [CMUdict licence/readme](https://github.com/cmusphinx/cmudict/blob/master/README)
57. [g2p-en](https://pypi.org/project/g2p-en/)
58. [Leokani G2P](https://huggingface.co/milliwattlabs/leokani-g2p)
59. [Kokoro Core ML](https://github.com/laishere/kokoro-coreml)
60. [YIN paper](https://pubmed.ncbi.nlm.nih.gov/12002874/)
61. [pYIN implementation](https://github.com/c4dm/pyin)
62. [CREPE implementation](https://github.com/marl/crepe)
63. [CREPE paper](https://arxiv.org/abs/1802.06182)
64. [2026 pitch-estimation benchmark](https://github.com/lars76/pitch-benchmark/blob/main/BENCHMARK.md)
65. [GOP/articulation-score variability study](https://pmc.ncbi.nlm.nih.gov/articles/PMC9879020/)
66. [Forced-alignment error and pronunciation scoring study](https://pmc.ncbi.nlm.nih.gov/articles/PMC11977302/)
67. [Prosody comparison using DTW](https://www.isca-archive.org/wocci_2014/sztaho14_wocci.html)
68. [CAPT/pronunciation technology review](https://www.mdpi.com/2079-9292/10/3/235)
69. [RevenueCat State of Subscription Apps 2026](https://www.revenuecat.com/state-of-subscription-apps)
70. **Unrecoverable:** exact Reddit/X/review-post URLs, if any, whose only identifiers were lost `cite` markers in the exported original report. I cannot reconstruct these safely without inventing them.
71. **Unrecoverable:** any other supporting webpage that appeared only in the earlier session’s internal citation metadata and is not identifiable from the surviving report context.

## ZIPA risk: could it hear the pronunciation it expects rather than the one the learner made?

**Measured fact:** this is a real risk, and the ZIPA paper itself contains unusually direct evidence of it. ZIPA was trained largely from speech paired with pronunciations generated from lexicons/G2P rather than human narrow phonetic transcription. In its L2 analysis, the authors explicitly observe that phone-recognition models “smooth out” phonetic variation and show an example where ZIPA’s output agrees more closely with the **standard dictionary pronunciation** than with the linguist’s transcription of what the L2 speaker actually produced. The paper describes this as failure to capture the actual sociophonetic variation. [ZIPA paper](https://aclanthology.org/2025.acl-long.961/) and [Figure 2 in the PDF](https://aclanthology.org/2025.acl-long.961.pdf).

That distinction matters enormously for Ichido. ASR and phone recognition are normally rewarded for *normalising away* acoustic variation and recovering intended linguistic content. Mispronunciation detection wants nearly the opposite behaviour: preserve a brief /θ/→/s/, vowel centralisation, missing release, voicing error or other deviation even when the intended word is obvious. The newest MDD research is now calling this out explicitly. The 2026 CROTTC-IF paper describes a **“linguistic trap”** in which canonical prompts bias systems towards the expected sequence, and an **“acoustic trap”** in which CTC's sequence-level objective smooths transient pronunciation evidence; its prompt-free approach reaches **71.77% F1 on L2-ARCTIC**. [Geng et al., Interspeech 2026](https://www.isca-archive.org/interspeech_2026/geng26_interspeech.html).

So the answer to “could ZIPA miss a real learner error?” is **yes, plausibly and for exactly the mechanism you fear**. What is *not* established is the magnitude. I found no published experiment reporting ZIPA’s phone-level false-acceptance rate, precision/recall/F1 or calibration as an L2-English MDD system. Its published metric is phone recognition, and its L2 analysis is evidence of canonicalisation bias rather than a full MDD benchmark. Treating a ZIPA posterior as a calibrated “pronunciation correctness probability” would therefore be an unsupported step.

There is relevant evidence from models trained specifically for MDD. Xu et al.’s wav2vec2-based L2-ARCTIC system reported **F1 ≈ 0.610** for mispronunciation detection; later pseudo-labelling work improved MDD F1 by **2.48 percentage points** while also reducing phone error rate. These papers demonstrate that SSL acoustic encoders can work for MDD, but they do not publish a ready-made, commercially permissive, sub-150-MB iPhone checkpoint matching those results. [Xu et al. 2021](https://www.isca-archive.org/interspeech_2021/xu21k_interspeech.html); [Yang et al. 2022](https://www.isca-archive.org/interspeech_2022/yang22v_interspeech.html).

The strongest **actually downloadable sub-150-MB MDD-oriented model** I found is [OpenPronounce/wav2vec2-base-phones-en](https://huggingface.co/OpenPronounce/wav2vec2-base-phones-en). It is a 95M-parameter wav2vec2-base student; its dynamic-INT8 ONNX file is **123 MB** and exposes 20-ms phone logits. Its model card reports, on the SpeechOcean762 test split, **word-level mispronunciation AUC 0.939** and Pearson correlations of **0.798 total, 0.759 accuracy, 0.837 fluency and 0.820 prosody**. These are author/model-card results rather than independent peer-reviewed validation, and importantly they are **not phone-level precision/recall/F1**. The author also warns that the model heard the SpeechOcean training population and has not been tested on other learner populations, so the apparent gain may be domain adaptation.

Its licence is also problematic for Ichido: the published OpenPronounce model is **AGPL-3.0-or-later**, with a separate commercial licensing route for closed applications. That makes it a useful benchmarking competitor, not an obvious dependency for a proprietary App Store binary. [Model card](https://huggingface.co/OpenPronounce/wav2vec2-base-phones-en).

The current small-model picture is therefore:

| Model | Actual deployable size | MDD evidence | Licence fit for closed paid Ichido | Assessment |
|---|---:|---|---|---|
| ZIPA CR-CTC Small INT8 | **70.7 MB** | No direct MDD F1; paper itself reveals canonicalisation bias | **CC BY 4.0** | Best permissive small **phone acoustic base**, not a proven scorer |
| OpenPronounce wav2vec2-base-phones-en INT8 | **123 MB** | SpeechOcean word AUC **0.939**; scoring correlations published in model card | AGPL unless separately commercially licensed | Best small **MDD-oriented checkpoint** I found, but licensing/generalisation are concerns |
| wav2vec2 MDD research systems | Quantised base architecture would plausibly fit around this class, but no verified sub-150-MB deployable package from the papers | L2-ARCTIC F1 ~**0.61** and later improvements | Depends on checkpoint/data | Research evidence, not an off-the-shelf iPhone component |
| CROTTC-IF | No verified sub-150-MB mobile checkpoint found | **71.77% F1** L2-ARCTIC | Deployment/licence/size unresolved | Strong evidence about the *right objective*, not presently a drop-in mobile model |

The most important architecture change I would make to the plan is therefore subtle: **do not make “ZIPA forced alignment + GOP” the sole detector.** Use ZIPA as the compact acoustic evidence source, but maintain two interpretations of that evidence: a constrained expected-phone alignment and an unconstrained/free phone hypothesis. A phone should become “try again” only when several pieces agree: expected-phone evidence is weak, a plausible competing phone has materially stronger evidence, alignment is stable, and the segment is acoustically adequate. If the constrained path looks canonical but the free decode says something different, that is exactly where “not sure” is safer. This design is an inference from the ZIPA/CROTTC findings, not a published benchmark result.

**Recommendation for Ichido:** keep ZIPA Small as the leading permissively licensed mobile *acoustic model*, but stop thinking of it as the correctness judge. Prototype an **expected-phone path + free-phone path + phone-specific calibration layer**, and benchmark false acceptance aggressively on held-out L2 speech. OpenPronounce is the best current sub-150-MB comparison baseline; CROTTC-IF is the research direction to watch.

## ZIPA Small licence, sherpa package size and actual iPhone evidence

There is an important licence distinction. The [ZIPA code repository](https://github.com/lingjzhu/zipa) is **MIT-licensed**. Most standard ZIPA weights, including the regular CR-CTC Small checkpoint, are **CC BY 4.0**. The **noisy-student** `zipa-small-crctc-ns-700k` variant is instead **CC BY-NC-SA 4.0**, because of its training-data/model lineage. That noisy-student checkpoint is therefore unsuitable for a normal paid Ichido release without separate permission. If the previous report implied that all ZIPA Small weights had the same licence, that was too broad.

For the model you most likely want, [`anyspeech/zipa-small-crctc-500k`](https://huggingface.co/anyspeech/zipa-small-crctc-500k/tree/main), Hugging Face currently lists:

| File | Published size |
|---|---:|
| `model.int8.onnx` | **70.7 MB** |
| FP16 ONNX | about **132 MB** |
| FP32 ONNX | about **260 MB** |

The **70.7 MB number is the actual hosted model-file size**, not a parameter-count estimate.

The sherpa package [`sherpa-onnx-zipa-small-crctc-multi-lang-int8-2026-02-12`](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/offline-ctc/icefall/zipa.html) uses that INT8 model. sherpa's documentation displays the ONNX file as roughly **67 M** under `ls -lh`; the difference is simply human-readable unit/reporting convention. The extracted example directory is much larger because it includes test WAVs and supporting files. I could **not verify an authoritative exact byte count for the compressed `.tar.bz2` archive**, so I would not put a precise archive number in a product-size spreadsheet yet. The number to budget for the actual model weight is **70.7 MB**.

There is clear evidence that **sherpa-onnx itself runs on iOS**: its official documentation provides Swift/iOS build instructions and explicitly describes running real-time recognition on an iPhone or iPad. [iOS guide](https://k2-fsa.github.io/sherpa/onnx/ios/index.html); [Swift build guide](https://k2-fsa.github.io/sherpa/onnx/ios/build-sherpa-onnx-swift.html).

What I did **not** find is a published ZIPA-Small-on-iPhone benchmark with identifiable iPhone model, clip duration, threads, RTF, memory and power. sherpa's ZIPA page contains desktop/example performance output, but that is not an iPhone measurement and should not be transposed to one. I also found no documented production Core ML conversion of this ZIPA checkpoint with verified numeric equivalence. Therefore any statement such as “ZIPA runs at X ms on an iPhone 12” would currently be an estimate, not a measured fact.

There is another engineering issue for GOP. sherpa's high-level recogniser API is designed to give you decoded **tokens, text and timestamps**. The ZIPA model itself is CTC and contains the frame-level outputs you need, but sherpa's normal result object is not a documented GOP-logit API. For Ichido I would expect either to call the ONNX model more directly through ONNX Runtime or add a small native bridge exposing the frame logits, rather than designing the scorer around sherpa's decoded result. This is an implementation inference; verify the exported tensor names before committing to the integration.

For acceptance testing I would define explicit **product targets**, not claim them as known ZIPA measurements: warm processing of a 10-second Take in **<1 second on an iPhone 12**, ideally <500 ms; model-load memory comfortably below the point that the app risks jetsam; and no sustained thermal escalation after 10–15 back-to-back Takes. Measure iPhone 12/A14, one intermediate device, and your newest test device separately.

**Recommendation for Ichido:** use **standard ZIPA CR-CTC Small 500k INT8, CC BY 4.0, 70.7 MB**, not the non-commercial noisy-student checkpoint. sherpa-onnx gives you a proven iOS runtime path, but build a tiny benchmark app before product work because **ZIPA-specific iPhone latency remains unpublished**. Plan to expose raw CTC logits yourself.

## Arbitrary English text to phones: names, brands, jargon and natural reductions

For ordinary American English words, [CMUdict](https://github.com/cmusphinx/cmudict) remains an excellent on-device base. Its own licence text says use for research **or commercial purposes is completely unrestricted**. It includes numbered alternative pronunciations for words with multiple lexical variants. [CMUdict README/licence](https://github.com/cmusphinx/cmudict/blob/master/README).

But CMUdict alone is not enough for Ichido precisely because Practices are user-written. Names, new brands, acronyms, product names, code terms and foreign borrowings will be common. A conventional fallback is [`g2p-en`](https://pypi.org/project/g2p-en/): it combines POS-based heteronym handling, CMUdict lookup and a neural OOV predictor; the Python package is only about **3.1 MB** and is Apache-licensed. The drawback is architectural rather than conceptual: it is an old Python-oriented package, not something I would embed wholesale into a native Swift app.

A much more interesting 2026 option is [Leokani G2P](https://huggingface.co/milliwattlabs/leokani-g2p). Its micro/mini ONNX variants are around **10.2–10.8 MB**, its code is MIT and published weights/lexicon assets are CC BY 4.0. Its model card reports strong performance on unseen names and rare words. Those are **developer-reported results**, and its phone inventory is not the same inventory ZIPA expects, so the conversion layer needs testing rather than assuming one-to-one equivalence.

For a solo developer, I would make the pronunciation pipeline deterministic and inspectable:

`typed text → tokenisation → lexicon lookup → contextual heteronym selection → OOV G2P → pronunciation variants → IPA/ZIPA-phone mapping`

The crucial design choice is to carry **a lattice of accepted pronunciations**, rather than collapse each word to one string of phones. For `either`, `route`, `data`, place names and many names, multiple variants may all be legitimate. Forced alignment can select the acoustically best valid path; Ichido should not tell a user to “try again” simply because they chose a recognised variant different from the first dictionary entry.

Heteronyms require **context**, not just spelling: `lead`, `read`, `record`, `wind`, `live`. A very small POS/context disambiguator is preferable to letting the acoustic scorer solve this downstream. For truly ambiguous names and brands, no G2P system can know the owner's intended pronunciation reliably from orthography alone. A compact UX escape hatch is therefore disproportionately valuable: “Pronounced differently?” → hear two or three candidates or enter/record an override.

Weak forms need the same multi-path treatment. In fluent English, function words such as *to, of, for, can, and, a, the* commonly reduce; connected-speech assimilation and deletion can also be perfectly natural. A canonical citation-form-only phone sequence will falsely mark fluent speech as wrong. Give common weak forms and well-attested reductions **optional low-cost alignment paths**, while keeping true intelligibility errors distinguishable. This is particularly important because ZIPA itself tends towards dictionary pronunciations; an overly strict lexicon would compound that bias.

I would also separate **“is this an acceptable pronunciation of the text?”** from **“does this imitate the Reference?”** A user may produce a perfectly good unreduced `/tuː/` where their Reference uses `[tə]`. That should be “good” for pronunciation, while the rhythm/reference view can show the reduction difference audibly.

For Spanish, the text-to-phone problem is considerably easier because orthography-to-pronunciation correspondence is far more regular than English. I would favour a small rule-based G2P plus exception lexicon before adding another neural model. The difficult part is not spelling but **dialect policy**—for example, seseo/distinción and region-dependent realisations—so Spanish should inherit the same “accepted variant lattice” concept from day one. That is an architectural recommendation rather than a new measured benchmark.

**Recommendation for Ichido:** ship **CMUdict + contextual variant handling + a tiny OOV G2P**, with a user pronunciation override. Leokani Mini is worth prototyping, but owning a tiny ARPAbet/IPA-output G2P model may ultimately be cleaner. Treat weak forms and legitimate variants as alternate paths, not errors.

## SpeechTranscriber: useful extra, but unnecessary for the core loop

For the known-text Ichido loop, **you do not need SpeechTranscriber to calculate the core feedback**. SpeechTranscriber is Apple's general-purpose speech-to-text module. Apple describes it as an on-device transcription model appropriate for normal conversation and provides `isAvailable` plus `supportedLocales` specifically because support depends on the current device's hardware/capabilities and installed/downloadable assets. [Apple documentation](https://developer.apple.com/documentation/speech/speechtranscriber).

Apple's WWDC25 description is attractive—it is fast, on-device, system-managed, automatically updated and does not add its model to your app binary or app memory budget—but those advantages matter most when you actually need transcription. Ichido already knows what sentence the learner intends to say. [WWDC25 SpeechAnalyzer session](https://developer.apple.com/videos/play/wwdc2025/277/).

The often-repeated “SE 2 fails / iPhone 12 works” boundary should **not** be treated as an Apple-supported specification. In the Apple Developer Forums thread you supplied, Apple DTS explicitly says that Apple typically does **not publish a hardware list** for SpeechTranscriber and tells developers to call `isAvailable` at runtime and provide a fallback. [Apple Developer Forums thread 802863](https://developer.apple.com/forums/thread/802863).

There is, however, an important limitation to ordinary **strict forced alignment**. If you tell the aligner “the audio contains exactly these phones in this order”, it is structurally predisposed to fit those phones somewhere. The 2024 alignment-free MDD work explicitly notes that conventional alignment-constrained approaches preclude or badly handle **insertions and deletions**. [Cao et al., Interspeech 2024](https://www.isca-archive.org/interspeech_2024/cao24b_interspeech.pdf).

So dropping SpeechTranscriber does **not** mean dropping word-error detection. Instead, use an **edit-aware phone alignment**:

- expected pronunciation lattice with explicit skip/deletion arcs;
- optional weak-form/reduction paths;
- unconstrained phone decode from the same acoustic model;
- sequence/edit comparison between expected and unconstrained phones;
- timing/SNR confidence gates.

A missing expected phone/word with a high-confidence skip becomes a potential deletion; confident extra phones in an otherwise unexplained interval become a possible insertion; a strong competing phone becomes a substitution. This is more aligned with Ichido's known-text task than running a whole second orthographic ASR engine.

There are limits. If a learner says a **homophone**, acoustic analysis cannot distinguish lexical identity: *their* and *there* can be acoustically identical. Likewise, a completely different word whose realised phone sequence is identical or almost identical cannot be diagnosed as a spelling/semantic substitution from audio alone. SpeechTranscriber would not solve the fundamental homophone problem either.

My **recommended product floor is an estimate, not an Apple requirement**: **iOS 17 and iPhone 12/A14 or newer** if SpeechTranscriber is omitted from the required path. ZIPA/sherpa itself does not impose that exact floor; this is about limiting performance QA and keeping a solo-developer device matrix sane. If you want an even leaner support burden, iOS 18 is defensible. I would not make Apple Foundation Models mandatory either: your scoring path should remain functional without Apple Intelligence, with static/articulatory feedback templates where Foundation Models are unavailable.

The benchmark I would use to validate that floor is also a product target, not an observed result: a 10-second recording should return its complete word/phone feedback in <1 second after Stop on the oldest supported phone, with repeated Takes not causing visible thermal throttling.

**Recommendation for Ichido:** **drop SpeechTranscriber from the required v1 scoring pipeline.** Build edit-aware phone alignment plus unconstrained phone decoding instead. Target **iOS 17 + iPhone 12/A14** as a sensible initial floor, and treat Apple's `SpeechTranscriber.isAvailable` as an optional future capability rather than a dependency.

## Calibration data: what can legally feed a paid app?

For commercial model development, the dataset situation is much tighter than the research literature can make it appear.

**SpeechOcean762 is the clear usable one.** OpenSLR publishes it under **CC BY 4.0**. The accompanying paper describes it as an open non-native English corpus for pronunciation assessment; it contains roughly 5,000 utterances from 250 Mandarin-speaking English learners, with pronunciation-related ratings from five experts. CC BY permits commercial use and adaptation provided its attribution/notice requirements are followed. [OpenSLR SLR101](https://www.openslr.org/101/); [SpeechOcean762 paper](https://www.isca-archive.org/interspeech_2021/zhang21x_interspeech.html).

Its weakness for Ichido is population coverage. It is heavily tied to **Mandarin-L1 English**, including its recording conditions and learner distribution. A threshold calibrated solely on SpeechOcean may therefore give a misleading sense of generality across Spanish-, Hindi-, Korean-, Arabic- and other L1 speakers. OpenPronounce's author makes exactly this sort of generalisation caveat when discussing its unusually strong SpeechOcean results.

**L2-ARCTIC is not commercially usable under its public licence.** The official Texas A&M page releases it under **CC BY-NC 4.0**. It is particularly attractive scientifically because it covers 24 L2 speakers from six L1 backgrounds—Arabic, Mandarin, Hindi, Korean, Spanish and Vietnamese—and includes hand-corrected phonetic material useful for MDD. But `NC` is the problem: tuning or training a paid commercial app from it is outside the straightforward public grant. The corpus site points users with other needs to its maintainers; obtain separate written permission before using it for Ichido's production scorer. [L2-ARCTIC official page](https://psi.engr.tamu.edu/l2-arctic-corpus/).

**The Cambridge Speak & Improve Corpus 2025 is also not a production-training source under its standard terms.** Its licence grants use for **non-commercial research and educational purposes only**. It is valuable research material, but not something I would feed into a paid-app calibration or derived scoring model without a separate agreement. [Cambridge dataset and licence](https://researchdatasets.cambridge.org/datasets/speak-and-improve-corpus-2025).

This creates an important distinction:

| Dataset | Public licence | Commercial Ichido tuning? | Main value |
|---|---|---|---|
| SpeechOcean762 | **CC BY 4.0** | **Yes**, subject to attribution/terms | Best open labelled L2-English pronunciation corpus for this purpose |
| L2-ARCTIC | **CC BY-NC 4.0** | **No under the public licence** | Excellent multi-L1 MDD benchmark if separately licensed |
| Speak & Improve 2025 | Bespoke **non-commercial research/education** | **No under standard licence** | Large L2 assessment research corpus |
| CMUdict | Commercial use unrestricted | Yes | Text/pronunciation lexicon, not calibration speech |

A further legal distinction matters: a dataset licence, source-code licence and model-weight licence are separate things. “The training data are CC BY” does not automatically mean every third-party checkpoint trained on a mixture of other models/data is commercially safe. ZIPA illustrates that clearly: the normal model and noisy-student model have different weight licences. Keep a **machine-readable provenance sheet** for every model, dataset, lexicon and generated derivative.

For launch I would calibrate conservatively from SpeechOcean and explicitly regard the resulting mapping as **provisional**. The long-term answer is a small Ichido-owned validation corpus with explicit commercial/model-training consent: repeated prompted English from speakers across several L1s, human phone/error annotations, multiple microphones/environments, and—critically—multiple repetitions of the same prompt so you can measure repeatability rather than only accuracy.

This is not legal advice; before shipping a model trained on any dataset whose licence interpretation is commercially consequential, the licence text and attribution implementation deserve counsel-level review.

**Recommendation for Ichido:** production-tune on **SpeechOcean762 only among the three major L2 sets above**, unless you obtain separate rights. Treat L2-ARCTIC and Speak & Improve as non-commercial research resources. Start collecting or commissioning a small multi-L1, commercially licensed Ichido calibration set much earlier than you otherwise would.

## References: Apple voices, Personal Voice and small local TTS

`AVSpeechSynthesizer` is attractive for v1 because it is already on the phone, has no app-model download cost and exposes the system's available voices, including higher quality tiers where installed. [AVSpeechSynthesizer](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer); [voice quality enum](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoicequality).

What I **did not find** is an Apple-published CAPT study establishing that premium/enhanced AVSpeechSynthesizer voices are a gold-standard pronunciation model for L2 learners, or a controlled intelligibility/prosody comparison proving that they are superior to a good human recording. So “natural enough for reference imitation” remains a product-test question, not a measured Apple claim.

I would also be careful with how the app frames TTS. A synthesised voice is useful for **segmental pronunciation, stress placement and a clean example**, but it should not imply that its exact timing or intonation is the single correct target. Natural English prosody is highly variable. That argues for the UI language “hear an example” rather than “the correct way”.

**Personal Voice should not be part of Ichido's commercial reference system.** Apple's iOS 26 licence explicitly restricts Personal Voice to the user's **personal, non-commercial use** and prohibits recording, publishing, redistribution and commercial-context uses outside that grant. Apple's support material also treats Personal Voice as an accessibility capability rather than a general-purpose commercial TTS asset. [iOS 26 licence PDF](https://www.apple.com/legal/sla/docs/iOS26_iPadOS26.pdf); [Personal Voice support](https://support.apple.com/en-ca/104993).

For an embedded neural alternative, [Kokoro Core ML](https://github.com/laishere/kokoro-coreml) is technically interesting. The conversion project is Apache-2.0 and reports an approximately **80 MB** Core ML deployment with very fast generation on an iPhone 16 Pro—about **16.9× real-time** in its own benchmark. Those are project-author measurements, not my independent iPhone test. The demo also shows that G2P/frontend integration is a meaningful extra piece rather than a free by-product of the acoustic model.

More importantly, **repository code licence is not enough**. Before bundling any Kokoro-derived TTS, you need to audit the upstream **model weights and each voice asset/training lineage**, because an Apache licence on conversion code does not magically relicense a voice checkpoint or its data. I would not add this dependency merely because the model is small.

For Ichido specifically, the user's own Reference has a major pedagogical advantage over any TTS model: it gives the DTW rhythm/pitch comparison a concrete target the learner actually chose. An imported clip also solves names and jargon elegantly: the app need not pretend a synthesiser knows how that company/person pronounces the word.

**Recommendation for Ichido:** use **AVSpeechSynthesizer as the zero-cost default example voice**, labelled as an example rather than truth, and make **record/import your own Reference** a first-class capability. Do not use Personal Voice commercially. Only add an ~80 MB neural TTS such as Kokoro if real user testing shows Apple's voices materially harm the practice experience.

## Pitch tracking and score repeatability

**Pitch tracking.** For this app I would start with **YIN**, not a neural pitch model. The original YIN paper specifically evaluates speech with laryngograph reference, describes a simple low-latency estimator and showed substantially lower error than contemporary alternatives. Its great engineering advantage for Ichido is that you can implement the published algorithm directly in Swift/Accelerate rather than shipping another model. [de Cheveigné & Kawahara, 2002](https://pubmed.ncbi.nlm.nih.gov/12002874/).

pYIN adds a probabilistic observation model and temporal decoding, which can make pitch tracks more stable, but the commonly used [`c4dm/pyin`](https://github.com/c4dm/pyin) implementation is **GPL-2.0**. You can study the algorithm/paper and independently implement the mathematics, but I would not incorporate GPL implementation code into a closed App Store project.

[CREPE](https://github.com/marl/crepe) is MIT-licensed and technically impressive. Its paper reports >90% raw pitch accuracy under a 10-cent criterion on its evaluation material, but CREPE was developed/evaluated heavily around monophonic musical-pitch data; those headline figures should **not** be read as “90% accurate on L2 spoken English recorded through an iPhone”. [CREPE paper](https://arxiv.org/abs/1802.06182).

For Ichido, absolute F0 to the nearest few cents is not the main problem. You need a **stable voiced/unvoiced decision and contour shape**. Compute log-F0/semitones, normalise for the speaker/reference median or range, reject unvoiced/low-confidence frames, smooth only enough to remove octave glitches, and run DTW over the voiced contour. That prevents the app from penalising a learner merely because their habitual pitch is an octave or a fifth away from the Reference.

A sensible **engineering starting point**, not a published optimum, is a 25–40 ms analysis window, ~10 ms hop, YIN confidence/aperiodicity gate, octave-jump correction and robust median filtering. Then compare it against CREPE-tiny on an internal 100–200-recording speech set. If YIN's contour-level errors rarely change the feedback category, keep the simpler implementation.

**Recommendation for Ichido — pitch:** implement **YIN yourself in Swift/Accelerate** for v1. Use relative semitone contours and DTW, not raw Hertz matching. Only add CREPE-tiny if a speech-specific internal benchmark shows that YIN's voicing/octave errors materially alter user feedback.

**Repeatability.** I did **not find a convincing published universal number of the form “the same learner repeats the same sentence five times and GOP varies by ±X”**. That absence matters: you should not choose a magic ±5-point threshold from the literature.

There is, however, evidence that raw GOP-like evidence is noisy. A study comparing GOP with an alternative articulation measure reports substantial variability in individual GOP frame/segment values and argues that considerable averaging is needed for stable estimates; its coefficient-of-variation analysis found GOP more variable across the examined databases. [Study](https://pmc.ncbi.nlm.nih.gov/articles/PMC9879020/).

Forced-alignment error adds another source of instability. A later study examining alignment quality and pronunciation scoring found that alignment differences can moderately change automated scores, while aggregation across utterances reduces some of the effect. [Alignment/scoring study](https://pmc.ncbi.nlm.nih.gov/articles/PMC11977302/).

And modern work is questioning the raw posterior itself. Logit-based GOP research argues that softmax probability scores can be overconfident, while phonological/context-aware variants improve discrimination under some conditions. There is therefore no strong basis for assuming a conventional `P(expected phone | audio)` is stable enough to expose directly to users. [Logit GOP, Interspeech 2025](https://www.isca-archive.org/interspeech_2025/parikh25b_interspeech.pdf); [context-aware GOP](https://www.isca-archive.org/interspeech_2020/shi20g_interspeech.html).

The distinction between two kinds of repeatability is useful:

- **Identical audio replay:** with fixed model/runtime/settings, scoring should be effectively deterministic. A regression test should require essentially 100% label identity.
- **Speaker repeats the sentence:** acoustic production, microphone placement, room noise, segment durations and alignment all change. This is the repeatability users experience, and it needs empirical validation.

Your three-category UI is unusually well suited to solving this. I would explicitly optimise for **precision over recall**: “try again” should mean the app has strong evidence, while ambiguous phones fall into “not sure”. My proposed initial calibration targets—not published universal thresholds—would be: phone-level **“try again” precision ≥80%** on held-out L2 annotations; native/acceptable-pronunciation false alarms **<5%**; and immediate same-prompt repeat category agreement **>85%** for phones that are not near an uncertainty boundary.

If the calibrated model produces an error probability, an initial **design-only** band such as `good < 0.20`, `not sure 0.20–0.65`, `try again > 0.65` is more defensible than turning a raw GOP score into green/yellow/red. Those exact numbers must be fitted. For consecutive Takes, introduce a small hysteresis margin—say 0.10–0.15 probability—so a phone sitting on a boundary does not flip green/red on tiny score changes. Again, these are proposed product thresholds, **not measured literature constants**.

For progress, smooth over **multiple exposures**, not the current Take. An EWMA or rolling median over roughly 5–10 attempts can make the progress view stable while the Take detail remains honest about what happened *this time*. That preserves the learning connection between the user's audio and feedback.

**Recommendation for Ichido — repeatability:** treat stability as a launch metric. Calibrate **high-precision “try again” + wide “not sure”**, add hysteresis near decision boundaries, and smooth only longitudinal progress. Do not publish raw GOP numbers or a single percentage score.

## Pricing: what focused pronunciation apps charge, and what the data do not tell us

As of **December 2026**, focused pronunciation products span radically different monetisation models.

**Articulate** is the clearest one-time-price comparator. Its current Canadian App Store page says **“Premium Version $4.99” CAD**, one-time, with no subscription; the US listing describes Premium as a one-time purchase. This is a change from the **CAD $3.99** figure seen in an earlier snapshot, so the current number should replace that older figure in your notes. The listing also currently claims on-device/offline feedback and a feature set surprisingly close to Ichido's territory, including word retry, speech match and weekly progress. [Articulate Canada](https://apps.apple.com/ca/app/articulate-ai-pronunciation/id6753924420); [Articulate US](https://apps.apple.com/us/app/articulate-ai-pronunciation/id6753924420).

**ELSA** remains subscription-led. The Canadian App Store currently exposes multiple SKUs and offer cohorts rather than one clean universal price: examples include **CAD $14.49 monthly**, **CAD $115.99/year** and **CAD $185.99/year for one Premium annual SKU**, plus other promotional/legacy options. In the US the current page shows **$19.99 monthly**, again alongside multiple annual/offering SKUs. Therefore I would not write “ELSA costs exactly X/year” without naming the SKU and storefront. [ELSA Canada](https://apps.apple.com/ca/app/elsa-speak-english-learning/id1083804886); [ELSA US](https://apps.apple.com/us/app/elsa-speak-english-learning/id1083804886).

**BoldVoice** is also subscription-first. Its Canadian listing currently shows a **12-month Premium CAD $199.99** SKU plus a collection of alternative/promotional Premium SKUs; only the first lesson is available without subscribing. Its US App Store currently exposes a **$149.99** 12-month Premium SKU in the listing returned by the store. [BoldVoice Canada](https://apps.apple.com/ca/app/boldvoice-accent-training/id1567841142); [BoldVoice US](https://apps.apple.com/us/app/boldvoice-accent-training/id1567841142).

So the market currently contains both extremes: roughly **CAD $5 lifetime** at one end and roughly **CAD $200/year** at the premium subscription end. Those prices are not directly comparable products—BoldVoice includes structured coaching/video/course content and ELSA has a much broader AI-learning system—but they show that “pronunciation app” alone does not determine monetisation.

I found **no credible public dataset comparing one-time purchase versus subscription conversion and long-run usage specifically for pronunciation/language-learning apps**. That is an important negative result. Claims such as “lifetime pricing retains users better” or “subscriptions convert better in language apps” would go beyond the evidence I found.

The strongest broad benchmark is [RevenueCat's State of Subscription Apps 2026](https://www.revenuecat.com/state-of-subscription-apps), covering more than **115,000 subscription apps and $16B+ in revenue**. It reports median Day-35 download-to-paid conversion of **10.7% for hard-paywall apps versus 2.1% for freemium subscription apps**, while one-year subscriber retention is almost identical—roughly **27% versus 28%**. But this is a comparison **within subscription businesses**, not lifetime purchase versus subscription, and it is not pronunciation-app-specific.

That distinction is critical. RevenueCat's evidence says a hard subscription paywall can produce earlier conversion than freemium; it does **not** establish that subscription is economically superior to a one-time licence for an offline utility with almost no marginal server cost. Nor does subscription-renewal retention even mean the same thing as retention after a lifetime purchase.

For Ichido, a one-time model fits the product architecture unusually well: the core value is local computation, there are no ongoing per-minute speech/LLM API costs, and “no account, no cloud audio, no recurring bill” reinforces the same privacy/trust story. That is a **strategic inference**, not a conversion result.

I would not match Articulate's CAD $4.99 simply because it exists. For a solo developer, that price leaves little room for years of maintenance, new language models and support. A more plausible **test range**, explicitly my estimate rather than market data, is around **US $19.99–29.99 / CAD $24.99–39.99 lifetime**, perhaps with a lower launch price and free limited practice before purchase. Paid major-version upgrades later are more aligned with the economics than inventing a subscription merely because competitors use one.

The user-supplied Grok research about billing traps is useful qualitative context and is consistent with why a transparent lifetime purchase could differentiate Ichido, but I have **not independently verified the claim that billing traps are the #1 reason pronunciation-app users quit**, so I would not present that ranking as established market evidence.

**Recommendation for Ichido:** test a **limited free experience + transparent lifetime Pro purchase**, not a subscription in v1. Do not anchor to Articulate's CAD $4.99; test something closer to **US $19.99–29.99 / CAD $24.99–39.99**. Public evidence does not prove lifetime pricing converts or retains better, so validate willingness-to-pay rather than treating the business model as settled.
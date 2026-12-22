# Gemini follow-up 1 (text copy)

> Text extracted automatically from [gemini-2-followup.pdf](gemini-2-followup.pdf) so it can be searched. The PDF is the source of truth; check it for tables and charts, which read badly here.

Ichido Follow-Up Research: Competitive,
Pedagogical, Market, and iOS
Engineering Analysis
Ichido enters an iOS pronunciation market in late 2026 that has shifted meaningfully over the
past year. The central finding across all nine research areas is that "100% on-device, private,
no-account" pronunciation coaching is no longer an uncontested solo moat: at least ten
indie iOS apps (eleven distinct titles across ten developers, plus two adjacent offline utilities)
now claim offline or on-device speech processing, with near-clones such as Saycent1,
Phonema2, and Articulate: AI Pronunciation3 advertising verbatim that "your voice never leaves
your phone." Yet none of these modern on-device challengers has reached breakout App
Store review volume, largely because raw local scoring without trustworthy error calibration,
natural reference audio, localized articulatory guidance, and reliable Bluetooth handling fails to
retain learners. Meanwhile, cloud incumbents (ELSA Speak, BoldVoice, and Speak) generate
substantial revenue while repeatedly frustrating serious users with aggressive trial billing, server
scoring lag, opaque or overly rigid "% native" grading, and broken AirPods recording5.
Across pedagogy, monetization, and market sizing, primary sources validate Ichido's core v1
design—custom-sentence "Practice," audio comparison, hand-written tips, no "% native" score,
and honest "not sure" states—while identifying five concrete adjustments before launch. First,
peer-reviewed studies (including a July 2026 class-randomized study of 74 Korean EFL
students) indicate that neural TTS can match or exceed human recordings for L2 vowel
perception and generalization10, whereas Apple's built-in AVSpeechSynthesizer defaults to
robotic Compact voices on most user devices—making an optional on-device neural voice pack
(such as quantized Kokoro-82M Core ML) substantially stronger than relying solely on system
voices11. Second, pairing selectable US and UK reference voices with an intelligibility-first
("clear and understood") default scorer resolves the documented gap between
applied-linguistics rubrics and learner preference for a concrete reference accent across
high-iOS markets, while deferring Australian English14. Third, Japan stands out as a premier
launch market (61.4% iOS share, ¥793.31B estimated language market, record-high TOEIC
S&W demand, and Japan's lowest IELTS skill sitting in Speaking), but Japanese App Store
reviews make clear that an English-only UI or Western articulatory metaphors sharply cap
adoption15. Fourth, RevenueCat's 2025–2026 subscription datasets show that pure freemium
converts 5× lower than hard paywalls (2.1% vs. 10.7%) and rarely supports paid iOS
acquisition, whereas hard paywalls raise refund rates by 70%—favoring a transparent hybrid
subscription plus lifetime model paired with a cardless first-session experience and organic
distribution25. Fifth, iOS 26's .bluetoothHighQualityRecording API resolves AirPods bandwidth
collapse on supported H2-chip AirPods outside the EU, while strict playback/record
AVAudioSession separation and narrowband fricative safeguards are essential to avoid the
1-star AirPods failures hitting BoldVoice and Speak7.

1. On-Device Competitors on iPhone
Confidence Level: High. Every competitor below is documented directly from Apple App Store
regional listings, version changelogs, Google Play Data Safety disclosures, and user reviews.
Two visibility caveats apply: Apple suppresses aggregate star ratings when an app has fewer
than five ratings in a given storefront (or immediately after a developer rating reset), and several
regional App Store snippets reflect local currencies (CAD, NZD, CHF, USD), which are labeled
explicitly.
A surge of indie on-device iPhone pronunciation apps shipped across 2026, driven by Apple
Neural Engine tooling, Core ML speech models, and iOS 26's native SpeechAnalyzer
framework31. Rather than entering an empty "offline pronunciation" niche, Ichido faces eleven
live iPhone apps across ten developers explicitly marketing on-device or offline speech
processing—plus two edge-case utilities. Crucially, however, no modern on-device entrant
has achieved meaningful App Store traction: virtually all sit at zero to three public ratings,
with the sole high-count exception (Speak 8000, 205 US ratings) being a repurposed legacy
App Store ID with reviews dating back to 201934.

App
(Developer
)

Pricing
Model

Rating &
Reviews

Practice
Languages
(UI)

Core
On-Device
Claim &
Feature
Overlap

Reviewer
Praise &
Complaints

Articulate:
AI
Pronunciat
ion (Andrei
Rusti)36

Freemium +
$3.99 USD /
€3.99
one-time
lifetime (cut
from $9.99;
frequent $0
Reddit
giveaways)3

Rating
recently
reset
(US/KR/HK)
; insufficient
ratings on
CA/BG/MX/
TR36

11 langs:
EN, ES, FR,
DE, IT, NL,
VI; JA, ZH,
KO, AR
(Beta) (13
UI langs)3

59.1 MB;
offline
feedback +
iOS 26
Apple
Intelligence
AI Talk/tips;
"your voice
never
leaves your
phone"; no
account3

Praise:
Challenging
Spanish
mode, saw
improveme
nt in 5
sentences36
.
Complaints
: Repeats
mastered
sentences;
flags errors
without
explaining
why or how
to fix;
lacked
translations
on
non-Apple-I
ntelligence
iPhones;
v2.2
removed
non-English
tips due to
inaccurate
suggestions
38
.

Saycent:
Pronunciat
ion Coach
(IndiMu)1

Free (sound
check + 2
sessions/da
y, 1 exam
item/day) +

5.0★ (3
ratings,
CA);
unrated US

EN, ES, FR
(US & UK
targets in
v2.0); EN

66.1 MB +
~356 MB
one-time
model; strict
sound-by-s

Praise:
Helpful
offline
coach, goal

$2.99 &
$24.99
CAD (CA
store;
monthly/ann
ual per
v2.0)1

overview1

UI1

ound
coloring,
"sound we
heard",
custom text,
ear training,
"your voice
is never
uploaded",
no account1

setting42.
Calibration
friction
(changelog
):
Repeatedly
tuned "fairer
scores for
natural
speech"
and
word-endin
g false flags
(will, cats,
it's, wants),
resetting
L/S/T
personal
bests1.

Phonema:
English
Pronunciat
ion (Jordi
Belda)2

Free (no
IAPs listed;
unlimited
practice)2

Unrated /
<5 ratings
across
US/AU/KR2

EN only (4
UI langs;
added
Korean &
Japanese
UI in v1.2)44

329.2 MB
bundled
model;
sound-by-s
ound
feedback,
pasted/OC
R custom
text, "your
voice never
leaves your
phone", no
account/limi
ts2

No visible
App Store
reviews in
checked
storefronts2.

Say the
Sound
(ex-Cadens
a / Pique)
(Core Arc
Studio
LLC)46

Freemium +
$12.99/mo
or
$79.99/yr
CAD Pro
(CA store;
legacy

Unrated /
<5 ratings46

7 langs: EN,
ZH, ES, FR,
DE, JA, KO
(guided
lessons
focus on
EN); 42 UI

499.6 MB;
optional
local model
+ Apple
on-device
ASR
fallback;

No visible
reviews;
three
rebrands
(Pique →
Cadensa →
Say the

$119.99/yr
IAP)46

langs46

shadowing,
minimal
pairs,
custom
phrases, no
account for
local
practice46

Sound) in
late 2026
indicate
positioning
iteration46.

SoundsRig
ht (耳顺英
语) (齐 席)47

Freemium
(20 min/day
free Pro) +
$2.99/mo,
$24.99/yr,
$69.99
lifetime
CAD
(regional
tiers 0. 99–
99.99)47

Unrated /
<5 ratings
on
CA/MA/NZ/
NO47

EN only (11
Kokoro
US/UK
voices); 18
content/tran
slation
langs; 3 UI
langs47

169.7 MB +
on-demand
ASR/TTS/tr
anslation
packs;
pasted/scan
ned articles,
44-phonem
e IPA drills,
"your voice
stays on
your
phone"47

No visible
reviews;
offers 1
month to 1
year free
Pro in
exchange
for social
shares and
App Store
reviews50.

Pronunciat
ion
Snapshot
(Marbatis
Systems
LLC)52

Free / no
subscription
(US listing)
or one-time
purchase,
no
subscription
(NE
listing)52

Unrated /
<5 ratings
across
storefronts53

American
EN only
(EN UI)53

633.5 MB
(ships ~550
MB speech
models;
offline from
minute 1);
15–60s take
or
.txt+audio
upload,
PDF report
for coaches,
"not an
accent
score",
Data Not
Collected53

No visible
reviews.
Strong
design
validation:
explicitly
frames
output as
sound
comparison
rather than
an accent
score53.

SpeakSign

Free / no

Unrated /

American

390.9 MB

No visible

al (Marbatis
Systems
LLC)55

subscription
, no
account55

<5 ratings57

EN only (20
sound
groups; EN
UI)56

(US; 636.6
MB PT/PH);
bundled
offline
sound
model,
custom text
up to 80
words / 800
chars,
explicitly
marks
"Checked"
vs. "Partly
checked"
and
discloses
model error
limits55

reviews.
Validates
explicit
uncertainty
communicat
ion ("model
estimates...
can miss or
mishear
sounds")55.

Accent
Test: AI
Voice
Detector
(Igor
Bidenko)59

Daily free
test +
$4.99/mo,
$19.99/yr,
$39.99
lifetime
USD (TT
store; 6. 99/
24.99 CAD
on CA
store)59

5.0★ (1
rating,
TW);
unrated on
CA/CH/RO5

EN only (16
native
accents +
L1
background
detection;
EN UI)59

241.2 MB;
on-device
accent
detection,
sound-by-s
ound
feedback,
"Hear it in
your own
voice"
conversion,
"your voice
never
leaves your
device"59

No detailed
written
reviews;
v2.0
changelog
specifically
notes fixing
AirPods,
Siri, and call
recording
drops60.

AI English
Coach:
Speak 8000
(惠娟高 /
Malt
Creative)34

Free,
ad-support
ed (Play
Data Safety
discloses
location &

4.8★ (205
US), 4.7★
(69 CA),
4.8★ (24
GB)34

EN only (3
UI langs)64

104.7 MB;
offline AI
voice
recognition
over 8,000+
fixed

Sparse
legacy
reviews
(e.g., 2019
GB review
"good") on

9

device ID
collection/s
haring)65

phrases
with native
audio
models (no
custom
text)34

a
repurposed
legacy App
ID
(485260460
)35.

Misheard:
Speech
Practice
(Meiotic
Inc.)66

14-day
cardless
free trial,
then $4.99
USD
one-time
(+1 free
daily word
forever)66

Unrated /
<5 ratings67

EN only
(EN UI)66

2.3 MB;
on-device
ASR
displaying
exact
transcription
errors on
user's
custom
misheard
word lists +
filler counts;
"Nothing
leaves your
device"66

No visible
reviews.
Notable
pricing and
honesty
benchmark:
explicitly
notes it
cannot alter
iOS
dictation66.

Pagespeak
: Read
English
Aloud
(Taeyoon
Kim)68

Free (no
IAPs
listed)68

Unrated /
<5 ratings68

EN only
(EN UI)68

6.7 MB
(requires
iOS 26.1+);
shadow
user's own
podcasts/au
diobooks
with
on-device
stress and
rhythm
comparison

No visible
reviews68.

68

Two further edge cases exist in the offline category: Learn English: Pronunciation (John
Doan, 1.7 MB, Free, 5.0★ from 2 US ratings) runs 100% offline with zero downloads by omitting
reference audio entirely and storing only user recordings69, while Echo OpenMind (99.5 MB,
7-day trial) provides offline real-time word highlighting prior to AI scoring72. Conversely,
established cloud specialists Speakometer (4.7★, 2.1K US ratings), Blue Canoe (5.0★, 2 CA
ratings), and prosody-focused SpeakTune (5.0★, 2 US ratings—pairing pitch-line overlays with

"the one thing to fix first" without storing recordings) do not claim offline phone-level scoring74.
Finally, Andrei Rusti's Articulate: AI Pronunciation (id6753924420) should not be conflated with
a separate cloud-based public-speaking app named Articulate (id6759934628), whose reviews
complain of hallucinated filler counts on silent recordings and "AI slop"77.
Strategically, Ichido's two closest direct rivals are Saycent and Phonema, while Articulate
serves as a cautionary tale on both pricing ($3.99 lifetime) and on-device LLM tips (which had to
be pulled from non-English languages due to inaccuracy)37. Ichido's clear differentiation across
this cohort lies in hand-written, acoustically grounded articulatory tips (never hallucinated
LLM guidance), calibrated three-state (good / try again / not sure) feedback that avoids
Saycent's over-strict word-ending false flags1, integrated pitch tracking alongside forced
alignment (bridging Saycent's phoneme drills and SpeakTune's melody focus1), and native
localization for Japan and subsequent languages.

2. BoldVoice "Practice My Text"
Confidence Level: High. Product structure, UI placement, and pedagogical critique are verified
via two 2026 peer-reviewed evaluations (Journal of Second Language Pronunciation and
TESL-EJ) alongside BoldVoice's official documentation, corroborated by verbatim US App
Store, Reddit, and Japanese 300-day user accounts. Internal feature-usage ratios are
proprietary and unavailable.
According to Emma Hayter's 2026 peer-reviewed review in the Journal of Second Language
Pronunciation (ResearchGate; John Benjamins) and a 2026 TESL-EJ evaluation (TESL-EJ Vol.
30), BoldVoice divides its navigation into three top-level tabs: For You, AI Chat, and Practice78.
While the default home feed (For You) steers users through SpeechScan-generated daily coach
videos, Practice My Text (also described as Practice Your Own Text in BoldVoice's official
guide) sits as the first icon at the top of the Practice screen—making it the flagship
self-directed utility inside Practice, though structurally secondary to the scripted video curriculum
and listed under "Additional Learning Resources"79.
Step by step, the workflow closely previews Ichido's custom-sentence loop while exposing three
structural trade-offs:
1. Custom text input and TTS reference: The user types or pastes a word, phrase, or
sentence. Because Hollywood dialect coaches cannot pre-record arbitrary text, BoldVoice
generates reference playback via Text-to-Speech (TTS)—relinquishing its primary
human-video differentiator on custom passages78.
2. Cloud recording upload and GOP scoring: The user records audio, which is uploaded
to BoldVoice's servers (and stored to train and improve its machine learning models per
BoldVoice's Privacy Policy82). BoldVoice's ASR returns phoneme-level Goodness of
Pronunciation (GOP) color feedback (green/red phoneme highlights in Hayter's review,
and a four-band Red 0–59% / Orange 60–79% / Yellow 80–89% / Green 90–100%
alignment scale across core BoldVoice practice exercises in TESL-EJ)78.
3. Paywall gating and single-accent scope: Custom-text access is restricted on the free
preview (HelloTalk Nov 2026 review), requiring BoldVoice's 24. 99–29.99/month or
$149.99/year subscription (with AI Chat tiers reported up to 180–200/year), and it targets

American English only78.
Learners who find Practice My Text speak highly of rehearsing real-world lines. A US App Store
reviewer praised the feature that "allows you to put in your own text and practice its
pronunciations, the bookmark feature also works amazing" (US App Store)9, and a non-native
actor on r/ENGLISH commended having "a place where I can put my own text and practice it
with the app" (Reddit)88.
The most actionable user report comes from a 300-day BoldVoice diary by a Japanese learner
(Sept 2026), who documented what they called the "Neon Sign Phenomenon" (ネオンサイン現
象) on multi-word sentences: while reading "I made three sugar cookies," attempt 1 flagged /r/ in
three, attempt 2 cleared three but flagged sugar, and attempt 3 flagged cookies, because
coarticulatory tongue transitions shifted across takes89. The learner relied on Practice My Text
specifically as a manual workaround to clip off the failing half of a sentence and drill it in
isolation89. Broader Reddit, Google Play, and App Store feedback surfaces three additional
failure modes on BoldVoice's sentence scoring: slow cloud processing on longer sentences
("if the sentence is too long, it will take a long time for analysis"90, compounded by late-2025
latency complaints in Malaysia91 and Japan22), persistent false rejections ("keeps saying that
you are mispronouncing the same word even though you have made the correction"9), and
inconsistent numeric scoring where deliberately mispronounced words still earn 80+ (Google
Play8; App Store92). Making custom sentences Ichido's instant, offline front door—with one-tap
phrase isolation—directly addresses every limitation of BoldVoice's strongest power-user
feature.

3. Reference Voices: TTS vs. Human, "Golden
Speaker," and Apple On-Device Quality
Confidence Level: High for TTS vs. human and Golden Speaker literature; Medium-High
for Apple Enhanced/Premium across non-English locales. Peer-reviewed experiments
(including a July 2026 neural-TTS study) and hands-on iOS developer benchmarks establish
clear quality and engineering trade-offs, though no peer-reviewed study directly benchmarks
Apple's Enhanced/Premium voices for L2 Spanish, French, or Japanese learners.

Learner Acceptance and Pedagogical Efficacy: TTS vs. Human
Recordings
Empirical CAPT research challenges the assumption that custom-sentence learners require
studio human recordings—provided synthesis quality crosses the modern neural threshold. In a
benchmark EFL evaluation, Bione & Cardoso (2020) (Language Learning & Technology, 24(1),
169–186; PDF, ResearchGate) compared TTS and human native English voices on sentence
dictation intelligibility, text comprehension, comprehensibility, and morphophonemic past -ed
identification. Sentence dictation intelligibility showed no statistically significant difference
between TTS (Median = 59.65%) and human speech (Median = 55.05%; Z = −0.153, p = .878),
and holistic comprehensibility ratings were comparable, although pre-neural TTS received lower
overall naturalness ratings93. Similarly, Liakin, Cardoso, & Liakina (2017) (CALL, 30(3–4);
ResearchGate) confirmed mobile TTS effectively trains French liaison, and Al-Shami &

Cardoso (2025) (CALL-EJ, 26(6), 21–42; Article) found four weeks of semi-autonomous TTS
training significantly improved adult L2 phonological awareness (N = 30) whether learners heard
varied TTS voices or a single voice95.
Most directly relevant to 2026 neural TTS, Park & Ahn (July 2026) (Korean Journal of English
Language and Linguistics, 26, 808–832; PDF) ran an 8-week classroom-based,
class-randomized HVPT perception-production program with 74 Korean 9th-grade EFL students
(Neural AI-TTS n = 34 vs. Human-recorded n = 40) across six English vowel contrasts (/i-ɪ/,
/ɛ-æ/, /ɛ-eɪ/, /ɑ-ʌ/, /ɔ-oʊ/, /u-ʊ/). From a statistically indistinguishable pretest baseline (p = .425),
both groups achieved significant gains on 2AFC vowel identification, the neural AI-TTS group
achieved significantly greater overall identification gains than the human-voice group,
and generalization to untrained human voices and novel words showed no significant
three-way interaction between groups10.
However, learner acceptance falls sharply if synthesis sounds robotic or mispronounces words.
A 2026 Computer Assisted Language Learning study (Taylor & Francis) cautions that
lower-quality synthetic speech can increase L2 cognitive load, while likability rises as synthesis
nears human quality97. Live App Store and Reddit reviews illustrate this cliff: users sharply reject
buggy synthetic voices on Duolingo ("The new AI voices are AWFUL... !!DO NOT LEARN ANY
TONAL LANGUAGE LIKE CHINESE ON THIS APP!!"98; Falstaff reading Spanish muy as
"moo-ee"99) and Praktika ("robotic" or "demonic" glitches100), whereas clean neural voices
paired with speed control and instant replay receive strong learner acceptance for custom
phrases102.

Peer-Reviewed Research on "Golden Speaker" Models vs. Human
Models
A well-replicated body of speech research shows that acoustic match between the reference
voice and the learner's own voice improves imitation outcomes. Building on Nagano &
Ozawa (1990)—where Japanese learners imitating prosodically converted recordings of their
own voices outperformed peers imitating a native speaker directly103—Probst, Ke, & Eskenazi
(2002) (reviewed in Ding et al., 2019) found that L2 English learners imitating a native voice
closely matched to their own fundamental frequency (F0) and articulation rate improved
significantly more than those imitating a poorly matched voice104.
Ding, Levis, Gutierrez-Osuna, et al. (2019) (Speech Communication, 115, 51–66; PDF)
operationalized this concept in the Golden Speaker Builder (GSB), combining segmental and
prosodic accent conversion so learners hear a native-accented version of their own voice;
evaluations by native raters (n = 50 comprehensibility, n = 45 fluency) reported improved fluency
and comprehensibility104. Kusz (2023) (PSLLT Proceedings, N = 35 Polish students, 3 weeks)
replicated significant comprehensibility and fluency gains while emphasizing that GSB still
cannot replace explicit corrective feedback103. Pellegrino et al. (2024) (Languages, 9(1), 33;
MDPI, ResearchGate) confirmed measurable convergence toward L1 syllable duration, F0
mean, and F0 max following self-imitation, noting that self-imitation may also reduce
social-identity resistance to mimicking out-group accents105.
For Ichido v1, full on-device accent-converted voice cloning is heavy engineering (Apple's iOS

26 Personal Voice trains in under a minute from 10 prompts, but reproduces the user's existing
accent rather than converting it to a target accent107). Still, Ichido can capture a meaningful
portion of the Golden Speaker advantage at minimal cost by offering pitch-appropriate male
and female reference voices and normalizing pitch-contour overlays to semitones relative
to each speaker's median F0, letting users compare intonation shape cleanly regardless of
vocal-tract pitch74.

Quality and Pitfalls of Apple's Built-In AVSpeechSynthesizer vs.
On-Device Neural TTS
Apple's AVSpeechSynthesizer exposes .default (Compact, preinstalled), .enhanced (~100+ MB
download), and .premium (~100–500 MB neural download, offered only for select
voices/locales) assets (Apple Developer Docs; Speechly 2026 Guide; AnySpeech)108.
Production developer reports highlight four acute limitations if Ichido relies solely on
AVSpeechSynthesizer:
1. Siri voices remain locked away from apps: Through iOS 26, Siri voices are omitted
from AVSpeechSynthesisVoice.speechVoices() with no public API (openGym Issue
#1390; StackOverflow)12.
2. Robotic Compact defaults and manual-only upgrades: Most iPhones ship with only
robotic Compact voices preinstalled, and developers report some previously preinstalled
assets were dropped around iOS 18.6/2611. iOS provides no API to initiate
Enhanced/Premium voice downloads or deep-link directly into Settings >
Accessibility > Read & Speak > Voices (renamed from Spoken Content in iOS 26)12.
Users routinely hear robotic fallback audio unless manually coached through iOS
Settings11.
3. Mediocre prosody and API traps: In a November 2026 engineering benchmark (Adam
Wulf), even Apple's Enhanced/Premium voices were assessed as "fine, but not great" on
tone and intonation; furthermore, AVSpeechSynthesisVoice.speechVoices() blocks the
main thread for ~27 ms per call, and pitchMultiplier is ignored on some voices during
write(_:toBufferCallback:) rendering13.
4. Proven on-device alternative — Kokoro-82M Core ML (Apache 2.0): Real-iPhone
evaluations (openGym #1390; Adam Wulf; HuggingFace aufklarer/Kokoro-82M-CoreML)
report that Kokoro-82M (24 kHz StyleTTS 2 architecture) "sounds clearly more human
than any Apple voice" and natively covers all four of Ichido's roadmap
languages—English (US & UK, 27+ voices), Spanish, French, and Japanese12. An INT8
palettized Core ML export weighs just ~83–90 MB (vs. ~325–335 MB FP16) and can be
fetched on demand without inflating the App Store binary12. Production iOS apps
SoundsRight and Listen2 already ship Kokoro on iOS47. Three engineering guardrails
apply: normalize digits and acronyms ("$20", "API") prior to G2P; use 10s–15s synthesis
windows (or clean clause-boundary splitting) to avoid 5-second pitch resets while
balancing the 1.1–1.8s full-sentence render lag on 15s windows; and pin compute units to
.cpuAndNeuralEngine / hybrid CPU-ANE routing while validating memory/thermals on
physical iPhones (noting Listen2 restricts Kokoro to 6 GB RAM devices and

FluidInference flags GPU MPSGraph crashes under .all)13.
Recommended voice stack: Ship on-device Kokoro-82M Core ML (INT8 ~83–90 MB
optional/on-demand voice pack) as Ichido's primary Reference voice for human-grade 24 kHz
prosody across English (US/UK, male/female), Spanish, French, and Japanese, falling back
gracefully on <6 GB devices or zero-download launches to the best installed
AVSpeechSynthesizer voice (.premium → .enhanced → .default, queried off the main thread)12.

4. Pricing, Willingness to Pay, and Conversion
Benchmarks
Confidence Level: High for subscription, freemium, trial-length, and verbatim
price-sentiment data; Medium for cardless timed-trial conversion and standalone
one-time Education LTV. Mobile subscription benchmarks come from primary industry reports
(RevenueCat SOSA 2025/2026 covering 115,000+ apps and $16B+ revenue; Adapty 2026;
Duolingo FY2025 SEC Form 10-K). No independent App Store benchmark isolating
"no-credit-card timed trials" from standard freemium was found; SaaS opt-in vs. opt-out
figures are included strictly as directional context with that caveat.

Verbatim Learner Quotes on Fair Pricing (~$10–12/Month and
One-Time Lifetime)
Across App Store, Google Play, and Reddit discussions, learners draw a consistent distinction
between transparent ~$10–12/month or one-time lifetime options versus forced $150+/year
auto-renewing commitments:
● Explicit $10–12/month fair-price anchor (Busuu US App Store, Katie15274926739):
"However the subscription is way out of my price range, and only the yearly option is
available. I would consider paying for it if there was a monthly subscription model
available for a reasonable price, $10-12 monthly"117.
● £99/year (~£8.25/mo, ~$10–11 USD/mo) called fair, with monthly flexibility requested
(Praktika UK App Store, 0nge): "At £99 full price for a year it is a fair price but I would
like to see a monthly or 3 month option so you can get a better feel before a full
commit."100.
● $10/month acting as a bridge to lifetime (Reddit r/babbel): "They have a free trial, and
then after that it's either $10/month or you can opt for the lifetime membership. I went for a
month and then after decided that a lifetime membership would be worth it."118.
● Lifetime judged fair when anchored to ~2 years of subscriptions (Babbel Google
Play, Brenna Koeppen, Jul 8, 2025): "Lifetime membership was kind of costly, but since
it cost me about as much as a couple years of the competition and I can see getting more
use out of it than that, was a good deal for a good learning program!"119.
● Lifetime loyalty on a pronunciation app (ELSA Speak US App Store, A girl from
Madagascar, May 5, 2023): "so the Pro membership is really worth the price. Now I am
on Lifetime Pro Membership and it is GREAT!"120.
● Explicit requests for a one-time option on BoldVoice: A Japanese BoldVoice
subscriber wrote on the JP App Store (App-Ranking archive): "あと、ELSAにあった、「買い

切りプラン」もあるといいです!" ("Also, it would be great to have a one-time purchase plan
like ELSA had!")22. On Reddit r/EnglishLearning, an ELSA Lifetime subscriber hesitated to
add BoldVoice "as it does not have lifetime membership and a bit expensive for me"121.
● Resistance to upfront credit-card gates (Cloud English YouTube): "it would be nice to
be able to try it at least 5 minutes, before entering our credit card. Nobody wants to enter
a credit card in a App you don't have the chance to see in action."122.
Important counter-evidence tempers lifetime optimism: experienced learners on
r/EnglishLearning and r/languagelearning repeatedly point out that pronunciation apps deliver
their steepest gains in the first 2 to 6 months ("I would not recommend using [BoldVoice] more
than say 3 months"90; "If you only use it for 6 months (180 days is a lot), you lose money by
paying for a year or a lifetime"123). That user lifecycle explains why forcing annual-only billing
triggers resentment on BoldVoice ($149.99/yr8), whereas offering Monthly + Annual + Lifetime
accommodates both 2–3 month interview/exam sprinters and multi-language,
subscription-averse learners.

No-Credit-Card Free Tiers (Freemium) vs. Hard Paywalls and Trial
Lengths
Across 115,000+ subscription apps and $16B+ in tracked revenue, RevenueCat's State of
Subscription Apps 2026 (Summary Blog; Growthcurve) reports a median Day-35
download-to-paid conversion rate of 2.1% for freemium versus 10.7% for hard paywalls (~5×

higher), producing Day-60 Revenue Per Install (RPI) of $0.38 for freemium vs. $3.09 for hard
paywalls (~8× higher), with nearly identical Year-1 retention across both models25.
Paid-acquisition math illustrates why pure freemium depends on organic growth: an industry
analysis combining Singular's Q1 2026 US iOS CPI ($4.60) with RevenueCat's medians
(caveated as separate app samples) implies roughly $219 per paying user at 2.1% freemium
conversion versus ~$43 at 10.7% hard-paywall conversion—compared against Adapty's 2026
Education average 12-month LTV of $45.10 (InsertAffiliate citing Adapty 2026; Adapty Pricing
Index)26. By contrast, organic scale allows freemium to compound over long windows:
Duolingo's FY2025 SEC Form 10-K reports ~9% of monthly active users were paid
subscribers as of December 31, 2025128.
However, hard paywalls carry a severe refund and reputation penalty in Education. In
RevenueCat's 2025 dataset (75,000+ apps, cited via Airbridge), hard-gated apps incurred 70%
higher median refund rates (5.8% vs. 3.4%), and Education already posted the highest
baseline category refund rate at 4.86%27. BoldVoice co-founder Anada Lakra confirmed this
exact dynamic on RevenueCat's Sub Club podcast (Caddie summary): "A hard paywall and a
no-exit discount lifted trial starts, but refunds erased the gains"87. Similarly, ELSA Speak's 7-day
auto-renewing trial has produced a heavily negative Trustpilot profile (25 of 37 reviews 1-star,
predominantly citing unexpected annual billing)129. As directional non-mobile context, SaaS
CRO benchmarks report ~18–18.2% trial-to-paid conversion for opt-in (no-card) trials vs.
~48–48.8% for opt-out (card-required) trials (Dock; Grafit), though opt-in funnels draw larger
top-of-funnel volume and lower chargeback friction131. When opt-out trials are offered on mobile,
RevenueCat's September 2026 trial study (17,000+ apps) finds that 5–9-day trials convert at
37.4% and 17–32-day trials at 42.5%, versus just 25.5% for ≤4-day trials (despite 46.5% of
apps shrinking trials to ≤4 days); on monthly plans, 10–16-day trials lift first-renewal retention
to 64.2% vs. 57.4% for 5–9-day trials26.

One-Time / Lifetime Purchase vs. Subscription in Education and
Language Apps
Consumer demand for non-subscription options is rising, even as annual subscriptions remain
the Education revenue anchor. Across Adapty's 2026 benchmarks, one-time purchases and
lifetime plans grew from 6.4% of total app revenue in 2023 to 10.3% in 2025 (+3.9
percentage points)134. In RevenueCat 2026, roughly 25.7% of subscription apps offer a
lifetime tier (23.2% subscription + lifetime; 2.5% all three models), tightly clustered at
25%–29% across North America, Western Europe, and APAC25. Within Education, Travel, and
Shopping, annual subscriptions dominate at 59%–66% of plan volume25, while secondary
growth analyses summarizing RevenueCat's 2024–2025 studies note that annual subscribers
retain much higher at 12 months than monthly subscribers (33.9% vs. 13.8%, ~2.4× higher
per-user profitability per Foundry) and that recurring subscriptions typically generate 4–5× the
lifetime revenue of low-priced one-time unlocks (Note.com analysis)136.
Critically, RevenueCat 2026 documents an AI Retention Paradox: AI apps achieve 41% higher
Year-1 LTV ($30.16 vs. $21.37) but churn 30% faster (monthly AI plans retain 36% worse over
12 months, and overall Year-1 annual cancellation worsened from ~56% in 2025 to ~72% in

2026)26. Because Ichido executes 100% on-device with zero recurring cloud inference
costs, a Hybrid pricing architecture—$9.99/month, 59. 99–69.99/year (~$5–6/month), and
129. 99–149.99 Lifetime (~2–2.5× annual, or a $99.99 launch offer)—captures 2–3 month
sprinters, annual Education subscribers, and subscription-fatigued buyers without incurring
server cost burn or collapsing unit economics like Articulate's $3.99 lifetime37.

5. Japan Market: Reviews, Phonetics, UI Expectations,
and Exam Demand
Confidence Level: High. Backed by Japanese App Store listings and reviews, FY2025 official
statistics from IIBC (TOEIC) and the Eiken Foundation, IELTS 2024–2025 performance data,
Yano Research Institute's July 2026 industry report, and peer-reviewed L1-Japanese English
phonetics studies. One explicit gap: neither British Council, IDP, nor Eiken publishes Japan-only
annual IELTS candidate headcounts139.
Japan aligns unusually well with an iPhone-native pronunciation coach: 61.4% iOS mobile
traffic share (Jan–Sep 2026, StatCounter via MobiLoud; 60.41% in Nov 2026140)15, #1 globally
in learner seriousness (highest average time spent learning on Duolingo for two consecutive
years per the 2025 Duolingo Language Report)141, and #2 globally in English-learning
Google search intensity (#3 across all languages) at 2,991.2 monthly searches per million
residents (Word.tips Nov 2026)142.

Japanese App Store Reviews of Speak, ELSA Speak, and BoldVoice
Speak / AI英会話スピーク holds 4.5★ across 82,000 JP ratings (#4 Education)143 (alongside
domestic AI rival SpeakBuddy at 4.6★, 64,000 ratings144). Japanese users praise Speak for
easing speaking anxiety and encouraging daily output, yet strongly criticize opaque pricing
spanning confusing ¥800–¥6,000/month and ¥8,000–¥40,000/year tiers ("無料で短期間試せるこ
とよりも、ひと月あたりいくらかかるかの方が大事" — "Knowing the monthly cost matters far more
than a short free trial"), erratic ASR substitutions, and limited intermediate/business
courses143.
ELSA Speak JP holds 4.6★ across 64,000 JP ratings (#106 Education)146, supported by a
Tokyo subsidiary established in 2023147. Experienced Japanese learners praise syllable-level
drilling, but report that achieving high scores demands unnaturally slow, hyper-articulated
speech held inches from the microphone ("不自然なほどゆっくりと丁寧に発音し、スマフォの画
面が見えないくらい近くでしゃべらないとハイスコアになりません…単語をつなげたり、少しでも早口
だとダメ" — "Linking words or speaking at natural speed gets penalized"), alongside persistent
upsell prompts and broken purchase restores for non-account guest users22.
BoldVoice JP earns 4.7★ but only 2,207 JP ratings—nearly 30× fewer than ELSA19. While
ELSA defectors praise BoldVoice's clean low-tap UX and tongue CG animations, Japanese
reviews (App-Ranking archive, Google Play JP, JP App Store, Words-Dawn) expose clear
localization failures: although buttons are translated into Japanese, coaching videos remain
English-only ("進行役の話が早すぎてしかも英語なので置いてきぼり感がはんぱない" — "the
host speaks too fast in English, leaving you completely behind"21), native-centric articulatory
metaphors ("舌をタコスの形にしろ" / "shape your tongue like a taco", blueberries, mints)

confuse Japanese learners22, non-IPA phonetic symbols irritate IPA-trained users19, mic
oversensitivity picks up clothing rustle22, server scoring slowed noticeably in 2025–202622, and
the ¥22,000–¥24,000/year fee lacks a one-time option22.

Core Japanese-Learner Pronunciation Struggles and UI Expectations
Peer-reviewed phonetics research identifies five high-impact priorities for Ichido's hand-written
Japanese-L1 tips. First, /ɹ/ vs. /l/ and F3 cue-weighting: Japanese has a single liquid flap
distinct from both English /ɹ/ and /l/, and Saito (2014) (survey of 120 experienced teachers;
ResearchGate) and Saito (2017) (ResearchGate) show Japanese learners default to F2 and
duration while ignoring F3—the primary acoustic cue for English /ɹ/—producing high
functional-load word confusions149. Second, vowel insertion (epenthesis) inside consonant
clusters and after word-final consonants: in a Waseda University corpus study of 71
Japanese learners (ICPhS 2015), 65 of 71 (91.5%) inserted epenthetic vowels (518 observed
cases following systematic Japanese rules: /i/ after /tʃ, dʒ/, /o/ after /t, d/, /u/ elsewhere), and
although frequency declines with proficiency (r = −0.5124, p < .001), even advanced speakers
persist in inserting extra vowels152. Crucially, Ueno et al. (ISAPh 2018) (PDF) found that
vowel epenthesis reduces perceived naturalness significantly more than intonation
errors for both native English and Japanese listeners (H(3) = 24.54, p < .01)153.
Third, katakana loanword interference (street → sutorīto, cookie → kukkī, theater, video)
reinforces Japanese mora counts and five-vowel approximations, leading learners to
overestimate intelligibility on familiar words (Speakometer Guide; 300-Day Diary; SCIRP
2023)89. Fourth, spectral vowel quality vs. length and missing fricatives: English contrasts
~15 vowels by spectral quality whereas Japanese contrasts 5 vowels primarily by length, driving
errors on /ɪ–iː/ (ship/sheep), /ɑ–ʌ/, and /æ–ɛ/, alongside /v–b/ and /θ, ð/149. Fifth, mora-timed
vs. stress-timed rhythm: equal-beat Japanese timing masks English lexical stress and schwa
reduction, whereas Tajima, Port, & Dalby (1997) (Journal of Phonetics, 25(1), 1–24; DOI)
demonstrated that aligning temporal/rhythmic patterns significantly improves native-listener
intelligibility of foreign-accented English154.
On UI expectations, Japanese App Store traction is unmistakable: Speak (82K ratings),
SpeakBuddy (64K), and ELSA (64K) provide native Japanese interfaces and explanations129,
and even indie on-device competitor Phonema prioritized Japanese and Korean UI in v1.244.
Shipping a full natural Japanese UI, Japanese-authored articulatory tips, standard IPA
notation, and transparent JPY pricing is essential to capture mainstream Japanese learners
rather than stalling at BoldVoice's ~2,200-rating ceiling19.

Japan Market Size and Official Exam Demand
Metric / Exam
Body

Official Volume /
Performance
(Vintage)

Growth &
Structural Signal

Primary Source

Japan Language

¥793.31B (FY2025

Traditional human

Yano Research

Business Market
(13 segments)

est.); ¥791.78B
forecast (FY2026)

online eikaiwa
facing headwinds;
AI/language apps
and exams are the
expanding
segments

Institute (Jul 29,
2026)23

TOEIC Program
(Japan Total)

~2,160,000 test
takers; ~3,900
organizations
(FY2025)

+60,000 test takers
and +700
organizations YoY

IIBC Press Release
(May 2026)20

TOEIC Speaking &
Writing (Japan)

~51,000 test takers
(public + IP); ~460
organizations
(FY2025)

All-time record
high (+30.8% YoY
from ~39K in
FY2024; +37.8%
from ~37K in
FY2023)

IIBC Press Release
(May 2026)20

Eiken Family
(Japan Total)

4,543,122
applicants (FY2025:
Apr 2025–Mar
2026)

Adult/"Other"
segment = 839,787
(+8.0% YoY from
777,531); S-CBT
(4-skill mic
speaking) =
588,000 (+15%
YoY)

Eiken Foundation,
2026 Report PDF160

IELTS (Japan
Performance &
Demand)

Japan headcount
undisclosed (global
~3.5M–4M+/yr; JP
fee ~¥29,400 in
2026 per test guide)

Japan Academic
overall mean 5.82
(GT 5.79);
Speaking is
Japan's lowest
Academic skill,
tied with China at
5.5 across 40
listed nationalities

IELTS 2024–2025
Data, BandLadder,
ResearchGate24

6. US and Canada Immigrants and Professionals
Confidence Level: High for official population sizing and coaching/app pricing; Medium
for discovery-channel shares. Demographic and earnings data come directly from the U.S.

Census Bureau (ACS), U.S. Bureau of Labor Statistics (May 2026 release), and Statistics
Canada (2021 Census & September 2026 demographic estimates). Because no independent
survey measures exact acquisition-channel shares for pronunciation apps, discovery findings
synthesize founder disclosures and user reviews.

Population Size and Purchasing Power
North America offers Ichido's highest-ARPU, highest-iOS addressable base of non-native
English-speaking professionals. In the United States, the foreign-born population reached 50.2
million (14.8% of 340.1M residents) in 2024 (Migration Policy Institute / 2024 ACS) and 50.4
million in 2025 1-year ACS estimates (Congressional Research Service)166. Among U.S.
immigrants age 5+, 83% speak a language other than English at home (17% English only), with
47% reporting they speak English "less than very well" and ~36% speaking English "very well"
alongside a non-English home language (MPI / 2023 ACS)168. Top origin countries remain
Mexico, India, and China (in 2022 ACS: ~10.6M Mexico, ~2.84M India, ~2.83M China, ~1.9M
Philippines, ~1.4M El Salvador166).
In the labor market, the U.S. Bureau of Labor Statistics (May 19, 2026 release; 11-month 2025
averages excluding October due to the federal shutdown) reports that foreign-born workers
accounted for 19.1% of the U.S. civilian labor force (~32.26M in Table 1; 66.3% labor-force
participation; 63.5% employment-population ratio; 4.2% unemployment; ~30.8–30.9M
employed)170. Among foreign-born workers age 25+, 43.2% hold a bachelor's degree or
higher (BLS HTML), over one-third of employed immigrants work in management, business,
science, and arts occupations (Census), and college-educated foreign-born full-time
workers out-earn native-born peers: 1, 762/𝑤𝑒𝑒𝑘(~91,624/yr annualized) vs. 1, 735/𝑤𝑒𝑒𝑘(~
90,220/yr)170. Applying those rates as an order-of-magnitude sizing estimate (noting this
simplifies across age and language cross-tabs: ~30.9M employed × 43.2% bachelor's+ × 83%
non-English home language × 59.8% U.S. iOS share15) indicates roughly ~6–7 million
iPhone-using, college-educated, non-native English professionals in the U.S.—likely
conservative given Apple's 65% share of $600+ smartphones15.
Canada pairs the highest iOS share of any major country (64.4% in Jan–Sep 2026; 64.69%
in Nov 2026) (StatCounter via MobiLoud; Deploi)15 with the largest immigrant share in the
G7: over 8.3 million permanent immigrants (23.0% of population) in the 2021 Census plus
~83K–99K new permanent arrivals per quarter in late 2025–2026174, alongside 2,779,774
non-permanent residents (6.7% of Canada's 41.8M population as of July 1,
2026)—including 1,496,248 work-permit-only holders and 399,133 study-permit-only
holders (Statistics Canada, Sept 23, 2026; Table 17-10-0121-01)175. Roughly 76%–80% of
recent immigrant cohorts report a non-official mother tongue while speaking an official language
(Statistics Canada 2026), and 47.8% of NPRs (and 61%–66% of South Asian immigrants born
in Pakistan, India, or Bangladesh) hold a bachelor's degree or higher (StatCan 2023; StatCan
2025)178. Together, these cohorts represent an order-of-magnitude ~1.5–2.0+ million
iPhone-using, skilled non-native professionals and international students concentrated
heavily in Toronto, Vancouver, and Montreal.

Discovery Channels and Willingness to Pay (Apps vs. Tutors vs.

SLPs)
Founder interviews (BoldVoice on Sub Club / Caddie), Product Hunt, App Store reviews,
YouTube, and Reddit point to four primary discovery channels among North American
professionals: (1) free ungated web diagnostic wedges, exemplified by BoldVoice's 10–30
second Accent Oracle (aoracle.com), which generated 100,000 Korean tries overnight from a
Threads post and funneled high-intent users into downloads—whereas humor-driven TikTok
virality (300M+ views) brought far lower purchase intent87; (2) YouTube pronunciation
educators and app reviewers (Rachel's English, Hadar Shemesh, Fluent American, Cloud
English, Big Languages, Loïs Talagrand), whose comparison videos routinely pull 35K–400K
views122; (3) paid social ads on Instagram/TikTok, though overstated "AI avatar" ads trigger
1-star backlash when reality falls short7; and (4) peer forums and workplace career triggers,
where already-fluent professionals reject basic ESL classes ("adult education school and
program is a joke"9) and search ahead of interviews, client presentations, or promotions9.
Both the American Speech-Language-Hearing Association (ASHA) and Speech-Language &
Audiology Canada (SAC) classify professional pronunciation coaching as accent modification
(explicitly rejecting "accent reduction/elimination")189. Published 2026 pricing reveals a wide
umbrella beneath human clinicians:
Category &
Provider

Published 2026
Price (Currency)

Format & Scope

Source

Indie On-Device
Apps (Articulate,
Saycent,
SoundsRight)

3. 99–69.99 lifetime;
~2. 99–12.99/mo

Offline self-paced
drills

Saycent, Articulate,
SoundsRight37

Major Cloud
Pronunciation
Apps (ELSA,
BoldVoice, Speak)

7. 99–29.99/mo;
89. 99–159.99/yr
USD (BoldVoice AI
Chat up to $200/yr)

Daily drills, coach
videos (BoldVoice),
AI roleplay

IELTSBiz, Slova,
JSLP78

Online 1:1 Tutors
(italki, Preply,
Cambly)

italki $20/hr
median (from $4);
Preply $30/hr
median; Cambly
38–53/hr USD

Live conversation /
non-clinical tutors

SpeakDuo Live
Data, italki191

SLP Self-Paced /
Group Programs

$49.99/mo,
$399/yr, $479
lifetime USD

Structured video
courses + limited
live group/recording

San Diego Voice &
Accent, WizMantra
Toronto193

(English Pro); $399
5-wk intensive;
CAD $1,149
Toronto SLP group
(8×90 min)

feedback

Private 1:1
Licensed SLPs &
Coaches (US)

155–250/hr USD;
1, 488–2,025 per
10–12 session
package ($375
eval); 460–599/mo
retainers

1:1 Zoom with
CCC-SLP (doctors,
engineers, lawyers)

San Diego Voice &
Accent (Oct
2026)188

Private 1:1
Regulated SLPs
(Canada —
Toronto/Vancouve
r)

CAD 150–250/hr
($169 junior / $249
senior; $260 eval);
CAD 1, 690–2,490
per 10 sessions
(sometimes partially
reimbursable via
extended health
benefits)

Regulated
CASLPO/SAC SLP
sessions

SpeakFluent,
WizMantra,
WealthPerks83

For an immigrant software engineer, physician, or analyst earning ~$91K+ USD/yr, a 60–
70/year or $10/month app that privately drills their actual presentation or interview script costs
less for an entire year than 30 minutes with a licensed SLP83.

7. Feedback Design Evidence: Correction Count,
Fading Schedules, and Repetition Plateaus
Confidence Level: Medium-High. Grounded in peer-reviewed CAPT meta-analyses,
functional-load intelligibility experiments, and speech motor learning RCTs, with three explicit
evidence boundaries: (a) no peer-reviewed CAPT experiment directly isolates "1–2 vs. 3+"
simultaneous sound corrections, (b) speech motor learning findings on reduced feedback
frequency are far more mixed than limb motor learning, and (c) several repetition-volume
studies come from pediatric apraxia therapy rather than healthy adult L2 learners.

Optimal Number of Corrections Per Attempt (Focused vs.
Comprehensive)
Although no peer-reviewed CAPT trial empirically isolates an exact numerical cap (such as two
vs. four sound flags per utterance), three converging lines of evidence strongly support
surfacing only the top 1–2 prioritized corrections prominently while keeping full per-word
detail expandable on tap. First, syntheses in The Cambridge Handbook of Corrective Feedback
in Second Language Learning and Teaching (Cambridge Core) and controlled EFL trials (e.g.,
Bitchener, 2012; Al-Adab Journal RCT, N = 86) find that focused feedback targeting one or a
few features yields more resilient accuracy gains—especially for lower-to-intermediate
learners—and mitigates the cognitive overload, anxiety, and demotivation often attributed to
heavy unfocused markup, while noting that comprehensive markup still helps learners
intentionally revise a text196.
Second, Munro & Derwing (2006) (System, 34(4), 520–531; reviewed in Language Teaching &
Frontiers in Communication) and Suzukida & Saito (2021) (cited in Language Learning, Sept
2025) demonstrated that high functional load (FL) substitutions (/l–r/, /s–ʃ/, /n–l/, stressed
vowel contrasts) markedly lower listener comprehensibility, whereas low-FL substitutions
(/θ–t/s/f/, /ð–d/) rarely impede understanding151. Ranking Ichido's top 1–2 cards by functional
load × model confidence keeps learners focused on errors that actually matter to listeners129.
Third, meta-analyses by Ngo et al. (2024) (15 studies, 38 effect sizes, overall Hedges' g = 0.69;
ResearchGate) and the 2024 ReCALL systematic review (ResearchGate) confirm that explicit
corrective feedback outperforms opaque numeric scores (GOP) or dictation recasts, especially
for segmentals201. Li et al. (2016) (cited in Language Learning, 2025) showed optimal error
repair pairs (1) explicit notice of error + (2) replay of the learner's own error + (3) correct
reference replay—Ichido's core interface200. Crucially, Huang & Pan (2026) (cited in Language

Teaching, 2025) identified the longitudinal mediation pathway Perceived Diagnosticity →
Trust in AI Feedback → Pronunciation Self-Efficacy → Performance, echoing Neri et al.
(2002) (ARAL) and Felps et al. (2009)203 on how false rejections destroy learner trust. Ichido's
"not sure" badge is therefore a direct, evidence-backed trust safeguard.

Fading Feedback Schedules in Speech Motor Learning
In motor learning theory, Maas et al. (2008) (American Journal of Speech-Language Pathology,
17(3), 277–298; PubMed, PDF) proposed that 100% immediate Knowledge of Performance
(KP) accelerates in-session acquisition but fosters guidance dependence, whereas
lower-frequency or faded Knowledge of Results (KR) and delayed feedback encourage
internal error-detection and durable retention206.
In actual speech experiments, however, direct evidence for blindly reducing feedback frequency
is mixed. Bislick et al.'s (2012) systematic review (Aphasiology, 26(5), 709–728;
ResearchGate, ASHA) judged speech feedback-frequency and timing evidence "inconsistent
and inconclusive"209. A healthy-adult nonword RCT (PMC5544402, N = 32) comparing 100%,
50%, 20%, and 0% KR found no significant frequency effect on phoneme accuracy, though
50% feedback produced the largest long-term refinement in utterance duration (p ≤ .005
vs. 0%, 20%, and 100%)211. Similarly, a 60-adult rate-control RCT (PMC8556735) found no
significant retention difference across 100%, 20%, and 10% feedback (p = .347)212.
Where speech research shows a cleaner retention signal is delayed feedback combined with
learner self-estimation and self-controlled feedback. A healthy-adult speech motor study
(ResearchGate, 2019) found that 8-second delayed feedback (including self-rated delay)
significantly improved 1-day and 2-week retention and transfer (p = .04) while gradual
fading did not harm retention213. Chiviacowsky & Wulf (2002, 2005) (reviewed in
PMC4192721, which notes mixed direct speech replications) showed self-controlled feedback
promotes learner autonomy208, and a single-subject L2 accent-modification case study (Kim et
al., JSLHD; Capstone) improved intelligibility and naturalness using variable/random sentences
with summary KR after every four attempts215. Practically, Ichido should never silently withhold
feedback (which looks like a bug); instead, offer a "Listen First" / Self-Check mode once a
learner passes a phrase once—playing back Take vs. Reference before revealing sound
badges on tap.

Optimal Repetitions of a Single Phrase Before Gains Plateau
No peer-reviewed L2 CAPT study defines a fixed universal repetition count per sentence,
because plateau behavior depends critically on whether repetitions are accurate or errorful.
Per Maas et al. (2008) and clinical articulation RCT protocols (PMC10208915), only correct
productions reinforce accurate motor plans; repeatedly failing a phrase without adjustment
entrenches error patterns, so clinical protocols halt and swap/simplify targets when productions
stay inaccurate despite cues217. Stories of learners repeating a BoldVoice or shadowing line 30
to 80 times reflect sentence-level "neon sign" instability rather than optimal motor learning9.
In pediatric apraxia therapy—a useful but non-identical clinical proxy—Edeal &
Gildersleeve-Neumann (2011) (AJSLP, 20(2), 95–110; ResearchGate) and Maas et al. (2019)
(PubMed) showed higher total session volume (100+ trials across targets vs. 30–40)

accelerated learning, while one motor-intensity analysis observed a single-task learning-curve
plateau around ~45 repetitions (ResearchGate)220. For healthy adult speech, Kim et al.
structured 4–5 repetitions per sentence with 2–3s pauses across five varied sentences215, and
Aaron et al. (2026) (JSLHR, BU Stepp Lab PDF) found that longer inter-trial rest intervals
between vocalizations significantly increased vocal motor adaptation after-effects223.
Most decisively for app pacing, a Studies in Second Language Acquisition experiment
(Cambridge Core 2025/2026; PDF, N = 53) delivered six ~10-minute phonetic sessions (1
hour total) and found spaced practice roughly doubled effect sizes over massed practice at
immediate and delayed post-tests (consistent with broader 20%–40% retention advantages for
spacing, with equal and expanding intervals performing comparably)224. Over longer horizons,
Ngo et al. (2024) (ResearchGate) showed ASR training of ≤4 weeks rarely produces durable
gains, whereas 5–8 weeks and 9+ weeks yield substantial improvement203. After 4–6
unsuccessful takes on a single sentence, Ichido should gently prompt the user to isolate the
1–3 word problem span or defer the phrase to tomorrow's 10-minute spaced review.

8. Accent Targets: US vs. UK vs. Australian vs. "Clear
and Understood"
Confidence Level: High. Supported by official exam rubrics (IELTS, TOEFL iBT, OET),
StatCounter 2026 country-level iOS shares, and peer-reviewed EFL accent-attitude surveys
across North America, Europe, East Asia, and Australia.

The Intelligibility Principle vs. Concrete Reference-Model Demand
Both applied linguistics (Levis, 2005/2020; Thomson & Derwing, 2015) and every major
international English speaking exam endorse intelligibility over native mimicry227. Official IELTS
Speaking Band Descriptors specify at the top bands that "Accent has no effect on
intelligibility"16; TOEFL iBT Speaking Rubrics evaluate whether "Pronunciation is easily
intelligible; rhythm and intonation effectively convey meaning"229; and the OET Speaking Guide
(Criteria PDF) declares that "Accents are something celebrated by OET" while awarding Band 6
whenever "L1 accent has no effect on intelligibility"230.
Yet learner surveys expose a persistent learner–pedagogy gap: in Timmis (2002) (ELT
Journal, 56(3), 240–249; ResearchGate, >400 learners and 180 teachers), 67% of learners
still preferred a native-speaker pronunciation norm as a concrete benchmark, whereas 39%
of teachers anticipated learners would choose international intelligibility18. In practice, learners
want an auditory reference model to imitate, even when their personal goal is clarity rather
than erasing their identity (e.g., a BoldVoice user: "I am not trying to completely remove my
Malaysian accent. I just want to sound clearer to Americans"9; a 300-day Japanese learner: "大
人はネイティブを目指さなくていい" — "Adults don't need to aim for native"89).

Regional Breakdown Across High-iPhone Markets
General American / North American is the clear #1 default across the US (59.8% iOS),
Canada (64.4% iOS)—where General Canadian aligns closely with General American for
phonemic drills83—Japan (61.4% iOS), where school textbooks predominantly model North
American English (Sugimoto & Uchida, 2018; Matsuda, 2003)233, and Taiwan (56.3% iOS),
where Chien (2018) (Univ. of Glasgow PhD Thesis) found General American ranked distinctly
highest on both status and solidarity235. Media exposure drives similar demand in Asia: a survey
of Indonesian EFL students aged 13–18 (ResearchGate) reported 77.5% preferred American

English overall (with 57.5% choosing AmE as their speaking target, 25% BrE, and 17.5% their
local accent)236.
British English (SSBE / RP) is an indispensable second reference target across high-iOS
European and Commonwealth markets—Denmark (62.5% iOS), Switzerland (56.7% iOS),
Sweden (55.1% iOS), UK (50.8% iOS), and Norway15. Rindal (2010, 2019) (Scandinavian
Univ. Press; PDF) found Norwegian learners (Data set 2, N = 70) split 43% American, 33%
British, and 16% "Neutral"—with the neutral cohort explicitly rejecting dialect mimicry in favor
of "a cleaner form of English"17. In Western Europe, Carrie (2017) (IJAL, 27(2), 427–447;
ResearchGate) documented that Spanish EFL learners associate British RP with
professionalism and authority even while finding General American more socially
approachable238. Because ELSA Speak regularly receives European complaints for marking
British pronunciations wrong (SpeakDuo 2026)14, competitors including ELSA, Speakometer,
SoundsRight, and Saycent v2.0 all ship both US and UK voices1.
Australian English, despite Australia's 62.2% iOS share15, represents a low-priority niche as a
dedicated learner reference target. Australian language-attitude research (ANU, alongside a
March 2025 student thesis survey at Tampere University where >90% rated RP educated vs.
62.8% for GenAm) shows British RP retains top prestige while General Australian is viewed
favorably locally241, and international learners in Taiwan and Asia rate Australian below US and
UK models233.
Ichido resolves this tension cleanly by decoupling Reference Voice (US or UK—readily
supported by Kokoro-82M's 27 US/UK voices13) from Evaluation Mode: default to "Clear &
Understood" scoring that accepts valid US and UK allophones (rhoticity, intervocalic
/t/-flapping, bath/lot vowels) without penalizing mixed accents—fixing the exact mixed-accent
penalty ESL teachers criticize in ELSA243—while offering optional strict US or UK matching for
users who explicitly request it.

9. AirPods and Bluetooth Microphones on iOS: Failure
Modes and Engineering Practices
Confidence Level: High. Verified directly against official Apple AVAudioSession,
AVInputPickerInteraction, and WWDC25 iOS 26 documentation, Bluetooth SIG codec
specifications, acoustic phonetics measurements (Jongman et al., 2000/2024), and live
competitor App Store and Apple Developer Forum bug logs.

Five Exact Technical Failure Modes in Competitor Pronunciation Apps
First, silent fallback to the iPhone built-in microphone happens whenever an app configures
.allowBluetoothA2DP without .allowBluetoothHFP: Reference audio plays smoothly in AirPods,
while capture silently drops to the phone's internal mic. BoldVoice deliberately locks recording to
the phone mic to preserve audio quality—triggering 1-star App Store backlash from commuters
("When I am using airpods, I can hear all sounds in aipods, but when I talk, my recorded sound
is recorded from phone's microphone and not airpod's microphone! So in loud environment the
recording is extremely weak... I just CANNOT use this app", BoldVoice US App Store)9.
Second, Classic Bluetooth HFP bandwidth collapse destroys English fricatives and

sibilants. Classic Bluetooth cannot run stereo A2DP playback and a live mic simultaneously
(Silicon Labs; AudioSolver)244. Per Apple's allowBluetoothA2DP documentation, setting both
.allowBluetoothA2DP and .allowBluetoothHFP (replacing deprecated .allowBluetooth246) forces
iOS to prioritize HFP, dropping both playback and recording to a mono 64 kbps voice link using
either CVSD (8 kHz sample rate → 3.4–4.0 kHz audio cutoff) or mSBC wideband speech
(16 kHz sample rate → 7.0–8.0 kHz cutoff at lossy bitpool 26) (Bluetooth SIG LC3
Whitepaper; Habr)245. As Jongman, Wayland, & Wong (2000) (JASA, 108(3), 1252–1263;
ResearchGate) and Jongman (2024) (PDF) established, English alveolar sibilants /s, z/ peak at
4–5+ kHz (with cues up to 8 kHz), /ʃ, ʒ/ peak at 2.5–3 kHz, and nonsibilants /f, v, θ, ð/ carry flat
broadband spectra 10–15 dB quieter than sibilants30. Under 8 kHz CVSD, the spectral cues
separating /s/ from /ʃ/ and /f/ from /θ/ are low-pass filtered away, rendering phone-level fricative
scoring unreliable.

Third, AVAudioEngine sample-rate mismatches and broken route-change handling cause
crashes or silent takes. Transitioning between the 48 kHz built-in mic and 8/16 kHz HFP without
rebuilding the engine tap triggers the runtime exception required condition is false:

format.sampleRate == hwFormat.sampleRate (Apple Developer Forums)251. Even non-crashing
apps drop input silently across AirPods, car Bluetooth, and OS upgrades—as documented in
Speak US ("whether it be just on my phone, my AirPods, or my car microphone. Frequently it
just doesn't register"7), Speak AT253, Duolingo on iOS 27 / iPhone 18 Pro254, and ELSA Speak
(which still shipped Bluetooth audio detection fixes in v9.2.7, Nov 2026120).
Fourth, A2DP-to-HFP switching latency clips utterance starts: A2DP carries 130–250 ms of
output lag (AAC ~130–240 ms, SBC ~150–250 ms) versus 20–30 ms for HFP (Silicon Labs;
AudioSolver; Habr)244. Re-negotiating the Bluetooth link at record tap drops the learner's
opening syllable if the UI signals "Speak" before live audio buffers arrive253. Fifth, aggressive
system DSP under .voiceChat mode activates Voice-Processing I/O (AGC, noise
suppression, echo cancellation), which distorts playback cues (Apple Developer Forums) and
can gate quiet voiceless consonants (/h, f, θ/) or introduce metallic artifacts compared to raw
AVAudioSession.Mode.measurement (Apple Developer Forums — SoundAnalysis;
AVAudioEngine)257.

Best Engineering Practices for Ichido (Including iOS 26 Capabilities)
Because Ichido is turn-based (listen to Reference → record Take → compare playback) rather
than real-time full-duplex VoIP, its audio pipeline can cleanly eliminate all five failure modes:
1. Split playback and recording audio sessions: During Reference and Take playback,
use .playback (or .playAndRecord with .allowBluetoothA2DP without .allowBluetoothHFP)
so audio always plays through AirPods in full-bandwidth A2DP stereo rather than muffled
16 kHz HFP245. Activate Bluetooth capture only when recording a Take, and wait until the
first non-empty input buffers arrive (with a live input level meter) before displaying "Speak"
so opening consonants are never clipped245.
2. Adopt iOS 26 .bluetoothHighQualityRecording with EU and latency guardrails: On
iOS 26+, include AVAudioSession.CategoryOptions.bluetoothHighQualityRecording
alongside .allowBluetoothHFP28. On H2-chip AirPods (AirPods 4, AirPods 4 ANC, AirPods
Pro 2/3), this enables full-bandwidth capture (observed at up to 48 kHz in beta testing)
with automatic HFP fallback (WWDC25 Session 251; Engadget)29. Because Apple's docs
specify that .bluetoothHighQualityRecording is not supported in the European Union
and increases input latency (unsuitable for live calls, but ideal for Ichido's
record-then-analyze Takes), always query
inputPort.bluetoothMicrophoneExtension?.highQualityRecording.isSupported at runtime,
call setPrefersNoInterruptionsFromSystemAlerts(true) during recording, and drain trailing
audio buffers on stop so final consonants are not truncated28.
3. Expose explicit microphone choice via AVInputPickerInteraction (iOS 26+): Never
silently override AirPods to the phone mic like BoldVoice9. Present iOS 26's native
AVInputPickerInteraction (providing persistent input selection and live level
metering260)—plus a compact route selector via setPreferredInput(_:) on earlier iOS—so
commuters can record on AirPods while quiet-room users can pick iPhone Mic.
4. Use .measurement mode on the built-in mic and apply sample-rate-aware "not
sure" thresholds: Configure AVAudioSession.Mode.measurement on the built-in

microphone to disable aggressive OS voice-processing DSP, applying clean software
normalization before phone alignment and pitch extraction (avoiding .voiceChat)257.
Inspect live hardware sampleRate on every Take: whenever capture drops to ≤8 kHz
(CVSD), automatically widen the "not sure" confidence band on /s, z, f, v, θ, ð/ and display
a subtle hint ("Bluetooth mic is narrowband — iPhone mic recommended for S/TH
sounds") rather than issuing false red flags30.
5. Rebuild AVAudioEngine taps cleanly on every route change: Observe
AVAudioSession.routeChangeNotification and interruptionNotification264. On
.routeConfigurationChange, .newDeviceAvailable, or .oldDeviceUnavailable, stop the
engine, remove the tap, query inputNode.outputFormat(forBus: 0) after session
activation, instantiate a fresh AVAudioConverter from the live hardware format to Ichido's
model sample rate (e.g., 16 kHz mono float32), and reinstall the tap—eliminating
format.sampleRate == hwFormat.sampleRate crashes251.

What Changes for Ichido
1. Reframe positioning beyond "100% on-device / private / no account." Eleven live
iPhone apps (led by Saycent and Phonema) already advertise local privacy and
zero-account use1. Lead Ichido's App Store value proposition with trustworthy, zero-lag
custom-sentence practice, hand-written articulatory tips, speaker-normalized pitch
comparison, and honest "not sure" feedback, using on-device privacy as proof of
speed and craft rather than the sole hook38.
2. Adopt Kokoro-82M Core ML (INT8 ~83–90 MB on-demand pack) as the primary
Reference voice rather than relying solely on AVSpeechSynthesizer. Most iPhones
default to robotic Compact system voices, Siri voices remain inaccessible to apps, and
users cannot be deep-linked to Accessibility voice downloads11. Kokoro-82M (Apache 2.0)
covers English (US/UK), Spanish, French, and Japanese with 24 kHz neural quality that
outperforms Apple's built-in voices, allows male/female pitch matching to capture the
Probst et al. Golden Speaker effect, and aligns with 2026 neural-TTS perception
research10. Keep AVSpeechSynthesizer (.premium → .enhanced → .default, cached off
the main thread) as an instant zero-download fallback on <6 GB RAM devices, and
benchmark Kokoro memory and thermals on physical iPhones before launch13.
3. Add one-tap "Isolate Word / Phrase" inside Practice to solve BoldVoice's "Neon
Sign" loop. Power users manually clip failing sub-phrases into BoldVoice's Practice My
Text because full-sentence error flags shift across takes with coarticulation89. Allowing
Ichido users to tap any flagged word or 2–3 word span, drill it cleanly in isolation, and
jump straight back into the full sentence directly solves a documented competitor
frustration89.
4. Prioritize only the top 1–2 high-functional-load issues first, add a "Listen First"
Self-Check toggle, and nudge users out of >5-take loops. Keep every word tappable
for inspection, but elevate only the 1–2 highest functional-load, highest-confidence
targets at the top of the result card197. Once a user clears a sentence once, offer an
optional Self-Check mode (replay Take vs. Reference before revealing sound badges) to

foster internal monitoring and retention208, and after 4–6 stuck takes, suggest isolating
the problem phrase or scheduling it for tomorrow's 10-minute spaced review (which
roughly doubles L2 phonetic retention over massed repetition)218.
5. Ship both US and UK reference voices in English v1 (defer Australian) while
defaulting to "Clear & Understood" scoring. US + UK reference voices cover nearly
every high-iOS market globally without triggering ELSA's British false-error complaints14,
while an intelligibility-first default scorer accepts valid US/UK allophones rather than
penalizing mixed accents16.
6. Prioritize full native Japanese localization (UI + Japanese-authored articulatory tips
+ standard IPA toggle + upfront JPY pricing) early in English v1. Japan's 61.4% iOS
share, #1 learner seriousness, ¥793.31B language market, +30.8% YoY TOEIC S&W
surge, and IELTS Speaking bottleneck make it an exceptional launch market, while
BoldVoice's 2,207-rating cap proves English-only explanations, Western metaphors ("taco
tongue"), and missing IPA alienate Japanese buyers15. Tailor Japanese-L1 tips specifically
to /ɹ–l/ (F3 cue), epenthetic vowel suppression, katakana loanword traps, /ɪ–iː/
vowel quality, and stress-timed rhythm150.
7. Launch with a transparent Hybrid pricing model (~9. 99/𝑚𝑜, ~59.99–69. 99/𝑦𝑟, ~
129.99–$149.99 Lifetime) and a frictionless no-card first session—powered by
organic acquisition. Let learners experience custom-sentence practice immediately with
zero account and zero credit card to avoid Education's 4.86%–5.8% refund trap and
1-star billing backlash8. Show all plan prices clearly upfront (essential in Japan143), anchor
transparently against human SLPs (150–250/hr) and BoldVoice ($149.99/yr)84, and if
testing an opt-out annual trial, favor 7–14 days over 3 days (37.4%–42.5% vs. 25.5%
conversion26). Because freemium ($0.38 D60 RPI) rarely supports $4.60 US iOS paid
installs26, drive growth organically through App Store Search, Reddit (r/EnglishLearning,
r/IELTS, r/languagelearning), YouTube pronunciation-educator outreach, and an optional
free web intelligibility check inspired by BoldVoice's Accent Oracle without its
accent-insecurity framing8.
8. Engineer a turn-based, iOS 26–aware AVAudioSession pipeline with explicit
AirPods controls and narrowband fricative safeguards. Keep Reference playback
strictly on A2DP stereo; adopt .bluetoothHighQualityRecording and
AVInputPickerInteraction on iOS 26+ with runtime highQualityRecording.isSupported
checks (protecting EU users); record built-in mic audio in .measurement mode;
dynamically rebuild AVAudioEngine taps and AVAudioConverter on every
routeChangeNotification; and automatically widen "not sure" margins on /s, z, f, v, θ, ð/
whenever active hardware capture drops to ≤8 kHz CVSD28.

Works cited
1. Saycent: Pronunciation Coach - App Store - Apple,

https://apps.apple.com/us/app/saycent-pronunciation-coach/id6776219483
2. Phonema: English Pronunciation - App Store - Apple,

https://apps.apple.com/us/app/phonema-english-pronunciation/id6791111822
3. [iOS] [9.99−> 0 Free Lifetime for the next 48h] Articulate AI - Reddit,
https://www.reddit.com/r/AppGiveaway/comments/1t6kc8t/ios_9990_free_lifetime_
for_the_next_48h/
4. Articulate: AI Pronunciation - App Store - Apple,
https://apps.apple.com/ca/app/articulate-ai-pronunciation/id6753924420?platform=
vision
5. ELSA Speak - English Learning - Ratings & Reviews - App Store,
https://apps.apple.com/ua/app/1083804886?see-all=reviews&platform=iphone
6. ELSA Speak - English Learning - Ratings & Reviews - App Store,
https://apps.apple.com/nz/app/1083804886?see-all=reviews&platform=iphone
7. https://apps.apple.com/us/app/speak-language-learning/id1286609883?see-all=re
views&platform=ipad
8. https://play.google.com/store/apps/details?id=com.wellocution.androidapp&hl=en_
CA
9. BoldVoice: Accent Training - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/us/app/id1567841142?see-all=reviews
10.http://journal.kasell.or.kr/xml/50183/50183.pdf
11. Bug I cannot reproduce yet I get dozens of reports from users per day,
https://www.reddit.com/r/iOSProgramming/comments/1td34hh/bug_i_cannot_repr
oduce_yet_i_get_dozens_of/
12.Voice cues: a voice that sounds human, not robotic #1390 - GitHub,
https://github.com/DuarteSantos8/openGym/issues/1390
13.https://adamwulf.me/2026/11/kokoro-coreml-masked-export/
14.Speak vs ELSA Speak: Which Is Better for Real English?,
https://www.speakduo.com/blog/speak-vs-elsa-speak-which-is-better-for-real-engli
sh
15.https://www.mobiloud.com/blog/android-vs-ios-market-share/
16.IELTS Speaking band descriptors,
https://ielts.org/cdn/ielts-downloadable-assets/ielts-guidance-and-support/ielts-gui
des/ielts-speaking-band-descriptors.pdf
17.PhD revisited: Meaning in English 1 L2 attitudes, choices and,
https://www.scup.com/doi/10.18261/978-82-15-03074-6-2019-17
18.Native-speaker and English as a lingua franca pronunciation norms,
https://www.researchgate.net/publication/277200585_Native-speaker_and_Englis
h_as_a_lingua_franca_pronunciation_norms_English_majors'_views
19.BoldVoice: 英語スピーキング練習・アクセント学習アプリ - App Store,
https://apps.apple.com/jp/app/boldvoice-%E8%8B%B1%E8%AA%9E%E3%82%B
9%E3%83%94%E3%83%BC%E3%82%AD%E3%83%B3%E3%82%B0%E7%B7
%B4%E7%BF%92-%E3%82%A2%E3%82%AF%E3%82%BB%E3%83%B3%E3
%83%88%E5%AD%A6%E7%BF%92/id1567841142
20.TOEIC® Speaking & Writing Tests、 2025 年度の受験者数・採用,
https://www.iibc-global.org/iibc/press/2026/p305.html
21.BoldVoice: アメリカ英語の発音 - Google Play のアプリ,
https://play.google.com/store/apps/details?id=com.wellocution.androidapp&hl=ja

22.BoldVoice: 英語スピーキング練習・アクセント学習,

https://www.app-ranking.net/id/1567841142
23.語学ビジネス市場に関する調査を実施（2026年）,
https://www.yano.co.jp/press-release/show/press_id/4199
24.Which IELTS Section Is Hardest? Writing, by ielts.org's Data,
https://bandladder.com/guides/which-ielts-section-is-hardest
25.State of Subscription Apps 2026 - RevenueCat,
https://www.revenuecat.com/state-of-subscription-apps
26.How do you market a subscription app? - Growthcurve,
https://growthcurve.co/guides/app-growth/how-to-market-a-subscription-app
27.Hard Paywall vs Freemium in 2026: What 75K Apps Reveal - Airbridge,
https://www.airbridge.io/en/blog/hard-paywall-vs-freemium-2026
28.bluetoothHighQualityRecording | Apple Developer Documentation,
https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryopti
ons-swift.struct/bluetoothhighqualityrecording
29.iOS 26 updates for AirPods preview: Enhanced audio recording,
https://www.engadget.com/audio/headphones/ios-26-updates-for-airpods-previewenhanced-audio-recording-camera-remote-and-more-173036046.html
30.(PDF) Acoustic characteristics of English fricatives - ResearchGate,
https://www.researchgate.net/publication/12314438_Acoustic_characteristics_of_
English_fricatives
31.FluidAudio - Swift Package Index,
https://swiftpackageindex.com/FluidInference/FluidAudio
32.SpeechAnalyzer | Apple Developer Documentation,
https://developer.apple.com/documentation/speech/speechanalyzer
33.Apple SpeechAnalyzer vs Whisper (2026): What It Missed - LoroNote,
https://loronote.com/en/blog/apple-speechanalyzer-vs-whisper
34.AI English Coach: Speak 8000 - App Store - Apple,
https://apps.apple.com/us/app/ai-english-coach-speak-8000/id485260460
35.AI English Coach: Speak 8000 - Ratings & Reviews - App Store,
https://apps.apple.com/gb/app/485260460?see-all=reviews&platform=iphone
36.Articulate: AI Pronunciation - App Store - Apple,
https://apps.apple.com/us/app/articulate-ai-pronunciation/id6753924420
37.Articulate: AI Pronunciation - App Store - Apple,
https://apps.apple.com/bg/app/articulate-ai-pronunciation/id6753924420
38.Articulate: AI Pronunciation - App Store - Apple,
https://apps.apple.com/ca/app/articulate-ai-pronunciation/id6753924420
39.‎Articulate: AI Pronunciation App - App Store,
https://apps.apple.com/kr/app/articulate-ai-pronunciation/id6753924420?l=en-GB
40.Articulate: AI Pronunciation - App Store - Apple,
https://apps.apple.com/tr/app/articulate-ai-pronunciation/id6753924420?l=en-GB
41.Articulate: AI Pronunciation - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/hk/app/6753924420?l=en-GB&see-all=reviews&platform=i
phone
42.Saycent: Pronunciation Coach - App Store - Apple,

https://apps.apple.com/ca/app/saycent-pronunciation-coach/id6776219483
43.SayCent - App Store, https://apps.apple.com/ye/app/saycent/id6776219483
44.Phonema: English Pronunciation - App Store - Apple,
https://apps.apple.com/kr/app/phonema-english-pronunciation/id6791111822?l=en
-GB&platform=mac
45.Phonema: English Pronunciation - App Store - Apple,
https://apps.apple.com/au/app/phonema-english-pronunciation/id6791111822
46.Say the Sound: Pronunciation - App Store - Apple,
https://apps.apple.com/ca/app/say-the-sound-pronunciation/id6756591473
47.SoundsRight - App Store - Apple,
https://apps.apple.com/ca/app/soundsright/id6760121011
48.SoundsRight - App Store - Apple,
https://apps.apple.com/ma/app/soundsright/id6760121011
49.SoundsRight - App Store - Apple,
https://apps.apple.com/nz/app/soundsright/id6760121011?platform=watch
50.‎SoundsRight App - App Store,
https://apps.apple.com/no/app/soundsright/id6760121011?l=en-GB
51.SoundsRight - App Store - Apple,
https://apps.apple.com/cn/app/soundsright/id6760121011
52.Pronunciation Snapshot - App Store - Apple,
https://apps.apple.com/ne/app/pronunciation-snapshot/id6822370778
53.Pronunciation Snapshot - App Store - Apple,
https://apps.apple.com/us/app/pronunciation-snapshot/id6822370778
54.L'app Pronunciation Snapshot,
https://apps.apple.com/es/app/pronunciation-snapshot/id6822370778?l=ca
55.SpeakSignal - App Store - Apple,
https://apps.apple.com/vn/app/speaksignal/id6813969118
56.SpeakSignal - App Store - Apple,
https://apps.apple.com/us/app/speaksignal/id6813969118
57.‎SpeakSignal App - App Store,
https://apps.apple.com/pt/app/speaksignal/id6813969118?l=en-GB
58.SpeakSignal - App Store - Apple,
https://apps.apple.com/ph/app/speaksignal/id6813969118
59.Accent Test: AI Voice Detector - App Store,
https://apps.apple.com/ca/app/accent-test-ai-voice-detector/id6789564145
60.Accent Test: AI Voice Detector - App Store,
https://apps.apple.com/tt/app/accent-test-ai-voice-detector/id6789564145
61.Accent Test: AI Voice Detector - App Store - Apple,
https://apps.apple.com/ch/app/accent-test-ai-voice-detector/id6789564145?l=en-G
B&platform=mac
62.Accent Test: AI Voice Detector - App Store - Apple,
https://apps.apple.com/tw/app/accent-test-ai-voice-detector/id6789564145?l=en-G
B&platform=watch
63.Accent Test: AI Voice Detector - App Store - Apple,
https://apps.apple.com/ro/app/accent-test-ai-voice-detector/id6789564145

64.AI English Coach: Speak 8000 - App Store - Apple,

https://apps.apple.com/ca/app/ai-english-coach-speak-8000/id485260460
65.AI English Coach: Speak 8000 - Apps on Google Play,
https://play.google.com/store/apps/details?id=learning.english.speaking.ai.coach&
hl=en_CA
66.Misheard: Speech Practice - App Store - Apple,
https://apps.apple.com/us/app/misheard-speech-practice/id6806872515
67.Misheard: Speech Practice - App Store - Apple,
https://apps.apple.com/nz/app/misheard-speech-practice/id6806872515
68.Pagespeak: Read English Aloud - App Store - Apple,
https://apps.apple.com/us/app/pagespeak-read-english-aloud/id6828521752
69.Learn English: Pronunciation - App Store,
https://apps.apple.com/ch/app/learn-english-pronunciation/id6775637573?l=it&plat
form=mac
70.Learn English: Pronunciation - App Store - Apple,
https://apps.apple.com/pg/app/Learn%20English%3A%20Pronunciation/id677563
7573
71.Learn English: Pronunciation - App Store - Apple,
https://apps.apple.com/us/app/learn-english-pronunciation/id6775637573
72.Echo OpenMind: Learn English - App Store - Apple,
https://apps.apple.com/ca/app/echo-openmind-learn-english/id6793467080
73.Echo OpenMind: Learn English - App Store - Apple,
https://apps.apple.com/in/app/echo-openmind-learn-english/id6793467080
74.SpeakTune - App Store - Apple,
https://apps.apple.com/us/app/speaktune/id6764480721
75.Blue Canoe: Speak English - App Store - Apple,
https://apps.apple.com/ca/app/blue-canoe-speak-english/id1243030457
76.Speakometer-Accent Training AI - App Store - Apple,
https://apps.apple.com/us/app/speakometer-accent-training-ai/id1529508890
77.Articulate: speak smarter. - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/us/app/6759934628?see-all=reviews&platform=iphone
78.https://www.researchgate.net/publication/400632301_Enhancing_pronunciation_tr
aining_with_artificial_intelligence_Evaluating_the_BoldVoice_application
79.Enhancing pronunciation training with artificial intelligence,
https://www.jbe-platform.com/content/journals/10.1075/jslp.26016.hay?crawler=tru
e
80.https://tesl-ej.org/wordpress/issues/volume30/ej119/ej119m1/
81.The BoldVoice App Guide: How to Improve Your American Accent,
https://boldvoice.com/blog/boldvoice-app-guide
82.Privacy Policy | BoldVoice | American Accent Training App,
https://boldvoice.com/privacy
83.BoldVoice Referral Code — 10% Off Annual Plan + Free Trial,
https://www.wealthperks.ca/boldvoice-referral-code
84.33 Best Speaking Practice and AI Conversation Apps (2026) | Slova,
https://getslova.com/blog/best-apps-for-speaking-practice/

85.BoldVoice is an app built specifically to cater… | NeedAnAI,

https://needanai.com/tool/boldvoice
86.https://www.hellotalk.com/en/blog/boldvoice-review
87.BoldVoice: growth lessons and numbers - Caddie,
https://usecaddie.app/growth/apps/boldvoice
88.Pronunciation app for English : r/ENGLISH - Reddit,
https://www.reddit.com/r/ENGLISH/comments/1kvedna/pronunciation_app_for_en
glish/
89.https://dodofuka.com/bold-voice-300days/7123/
90.Accent training app BoldVoice : r/EnglishLearning - Reddit,
https://www.reddit.com/r/EnglishLearning/comments/1ftbyvq/accent_training_app_
boldvoice/
91.BoldVoice: Accent Training - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/my/app/1567841142?see-all=reviews&platform=iphone
92.BoldVoice: 发音训练 - 评分及评论 - App Store - Apple,
https://apps.apple.com/us/app/1567841142?l=zh-Hans-CN&see-all=reviews&platf
orm=mac
93.(PDF) Synthetic voices in the foreign language context - ResearchGate,
https://www.researchgate.net/publication/394645489_Synthetic_voices_in_the_for
eign_language_context
94.Synthetic voices in the foreign language context - ScholarSpace,
https://scholarspace.manoa.hawaii.edu/bitstreams/54f66cfe-2240-41a9-8c61-54a2
396388fa/download
95.The pedagogical use of mobile speech synthesis (TTS): focus on,
https://www.researchgate.net/publication/316032146_The_pedagogical_use_of_m
obile_speech_synthesis_TTS_focus_on_French_liaison
96.https://callej.org/index.php/journal/article/view/713
97.Using text-to-speech in second language research and assessment,
https://www.tandfonline.com/doi/full/10.1080/09588221.2026.2737122
98.Duolingo: Learn Languages - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/us/app/570060128?see-all=reviews&platform=mac
99.The Spanish video calls with Lily doesn't show corrections for my,
https://www.reddit.com/r/duolingo/comments/1qjubh8/the_spanish_video_calls_wit
h_lily_doesnt_show/
100. https://apps.apple.com/gb/app/1624701477?see-all=reviews&platform=iphone
101. https://play.google.com/store/apps/details/Praktika_AI_Language_Tutor?id=ai.
praktika.android&hl=en_ZA
102. Learning L2 pronunciation with a text-to-speech synthesizer,
https://www.researchgate.net/publication/329513433_Learning_L2_pronunciation_
with_a_text-to-speech_synthesizer
103. an interactive tool for pronunciation training - ResearchGate,
https://www.researchgate.net/publication/372615477_Limitations_of_self-imitation
_Effects_of_self-imitation_practice_on_L2_pronunciation_with_the_use_of_a_Gol
den_Speaker_Builder_-_an_interactive_tool_for_pronunciation_training
104. Golden speaker builder - PSI Lab,

https://psi.engr.tamu.edu/wp-content/uploads/2019/11/1-s2.0-S016763931930267
5-main.pdf
105. (PDF) After Self-Imitation Prosodic Training L2 Learners Converge,
https://www.researchgate.net/publication/377616001_After_Self-Imitation_Prosodi
c_Training_L2_Learners_Converge_Prosodically_to_the_Native_Speakers
106. After Self-Imitation Prosodic Training L2 Learners Converge ... - MDPI,
https://www.mdpi.com/2226-471x/9/1/33
107. Text-to-Speech Systems Compared - OpenGauntlet,
https://opengauntlet.com/tts-survey.html
108. AVSpeechSynthesisVoiceQuality | Apple Developer Documentation,
https://developer.apple.com/it/documentation/avfaudio/avspeechsynthesisvoicequ
ality
109. How to Change the Reading Voice on iPhone (iOS 26 & 27),
https://speechlyapp.com/blog/how-to-change-the-reading-voice-on-iphone/
110. How to Use Text to Speech on Mac: The Complete Guide (2026),
https://anyspeech.io/blog/how-to-use-text-to-speech-on-mac
111. Make the `say` terminal utility and NSSpeechSynthesizer work with,
https://stackoverflow.com/questions/61122378/make-the-say-terminal-utility-and-n
sspeechsynthesizer-work-with-siri-voices
112. Myro:Home Helper Scripting Guide - Myro Control,
https://www.myrocontrol.com/myrohome/assets/guides/Myro_Home_Helper_Scrip
ting_Guide.pdf
113. aufklarer/Kokoro-82M-CoreML - Hugging Face,
https://huggingface.co/aufklarer/Kokoro-82M-CoreML
114. pykokoro · PyPI, https://pypi.org/project/pykokoro/0.9.5/
115. Listen2: Text to Speech Reader - App Store - Apple,
https://apps.apple.com/ni/app/listen2-text-to-speech-reader/id6755753624
116. FluidInference/kokoro-82m-coreml - Hugging Face,
https://huggingface.co/FluidInference/kokoro-82m-coreml
117. https://apps.apple.com/us/app/379968583?see-all=reviews&platform=iphone
118. Is a lifetime subscription worth it? : r/babbel - Reddit,
https://www.reddit.com/r/babbel/comments/1w0xnw2/is_a_lifetime_subscription_w
orth_it/
119. https://play.google.com/store/apps/details/Babbel:+Aprender+idiomas?id=com.
babbel.mobile.android.en&hl=en_CA
120. ELSA Speak – English Learning - App Store - Apple,
https://apps.apple.com/us/app/elsa-speak-english-learning/id1083804886
121. BoldVoice VS ELSA Speak? : r/EnglishLearning - Reddit,
https://www.reddit.com/r/EnglishLearning/comments/1idkmpt/boldvoice_vs_elsa_s
peak/
122. Testing the Top 6 AI English Learning Apps with Free Features,
https://www.youtube.com/watch?v=dgLzHz3gTAI
123. Babbel lifetime for $130, worth it? : r/languagelearning - Reddit,
https://www.reddit.com/r/languagelearning/comments/1j6n0z7/babbel_lifetime_for
_130_worth_it/

BoldVoice: Pronuncia inglese - Valutazioni e recensioni - App Store,
https://apps.apple.com/it/app/1567841142?see-all=reviews&platform=iphone
125. The State of Subscription Apps in 10 minutes - RevenueCat,
https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-202
6
126. What Is LTV? How to Calculate It for Mobile Apps - Insert Affiliate,
https://insertaffiliate.com/blog/what-is-ltv-lifetime-value-mobile-apps/
127. How to calculate and interpret Customer Lifetime Value (LTV) - Adapty,
https://adapty.io/blog/customer-lifetime-value-ltv/
128. duolingodecember312025an - SEC.gov,
https://www.sec.gov/Archives/edgar/data/1562088/000162828026025737/duoling
odecember312025an.htm
129. Honest 2026 Review of Its Pronunciation Coach and IELTS Mode,
https://ieltsbiz.com/blog/elsa-speak-ielts-review
130. ELSA Reviews | Read Customer Service Reviews of elsaspeak.com,
https://ca.trustpilot.com/review/elsaspeak.com
131. Customer Onboarding Metrics: 14 metrics, KPIs & benchmarks,
https://www.dock.us/library/customer-onboarding-metrics
132. Conversion rate optimization best practices for SaaS in 2026,
https://www.grafit.agency/blog/conversion-rate-optimization-best-practices
133. How long should your free trial be? Data from 17,000+ apps,
https://www.revenuecat.com/blog/growth/free-trial-length
134. In-app subscription benchmarks for Utilities apps - Adapty,
https://adapty.io/blog/utilities-app-subscription-benchmarks/
135. Weekly vs Annual Subscription Apps Revenue 2026 - Airbridge,
https://www.airbridge.io/en/blog/weekly-vs-annual-subscription-app
136. A Guide to Monetization Design for Solo Developers Before Setting,
https://note.com/yss_dev/n/n5b747b0e885e?hl=en
137. Annual vs Monthly App Subs: Which Earns Creators More?,
https://www.builtbyfoundry.io/blog/annual-vs-monthly-subscriptions-creator-apps
138. AI Apps Convert Great But Churn 30% Faster - Creem,
https://www.creem.io/blog/ai-app-retention-paradox-churn-2026
139. IELTS（アイエルツ）受験者数の推移をデータ付きで紹介,
https://solo-ielts-toefl.com/test-takers-number/
140. iOS share of mobile page views by market - Shopify data - Deploi,
https://deploi.ca/shopify/data/charts/ios-share-of-mobile-visits-by-market
141. https://blog.duolingo.com/2025-duolingo-language-report/
142. https://word.tips/multilingual-world/
143. AI英会話スピーク - スピーキング練習で発音や英語を勉強 - App Store,
https://apps.apple.com/jp/app/ai%E8%8B%B1%E4%BC%9A%E8%A9%B1%E3%
82%B9%E3%83%94%E3%83%BC%E3%82%AF-%E3%82%B9%E3%83%94%E
3%83%BC%E3%82%AD%E3%83%B3%E3%82%B0%E7%B7%B4%E7%BF%92
%E3%81%A7%E7%99%BA%E9%9F%B3%E3%82%84%E8%8B%B1%E8%AA
%9E%E3%82%92%E5%8B%89%E5%BC%B7/id1286609883
144. ‎AI英会話スピークバディ-スピーキング/リスニング/英語学習アプリ,
124.

https://apps.apple.com/jp/app/ai%E8%8B%B1%E4%BC%9A%E8%A9%B1%E3%
82%B9%E3%83%94%E3%83%BC%E3%82%AF%E3%83%90%E3%83%87%E3
%82%A3-%E3%82%B9%E3%83%94%E3%83%BC%E3%82%AD%E3%83%B3
%E3%82%B0-%E3%83%AA%E3%82%B9%E3%83%8B%E3%83%B3%E3%82
%B0-%E8%8B%B1%E8%AA%9E%E5%AD%A6%E7%BF%92/id1129621266
145. Ratings & Reviews - Speak: Language Learning - App Store - Apple,
https://apps.apple.com/jp/app/1286609883?l=en-US&see-all=reviews&platform=ip
hone
146. ELSA Speak：AI英会話・発音・英語学習アプリ - App Store,
https://apps.apple.com/jp/app/elsa-speak-ai%E8%8B%B1%E4%BC%9A%E8%A9
%B1-%E7%99%BA%E9%9F%B3-%E8%8B%B1%E8%AA%9E%E5%AD%A6%E
7%BF%92/id1083804886
147. About ELSA Speak | Our Story & Mission, https://elsaspeak.com/en/about-us
148. 発音アプリ【BoldVoice】をやってみた - Your Kyoto Guide Waka,
https://words-dawn.com/boldvoice-english-app/
149. (PDF) Experienced teachers' perspectives on priorities for improved,
https://www.researchgate.net/publication/259550097_Experienced_teachers'_pers
pectives_on_priorities_for_improved_intelligible_pronunciation_The_case_of_Jap
anese_learners_of_English
150. (PDF) The perception-production link revisited: The case of,
https://www.researchgate.net/publication/314286600_The_perception-production_
link_revisited_The_case_of_Japanese_learners'_English_r_performance
151. Functional Load and the Teaching-Learning Relationship in L2,
https://www.frontiersin.org/journals/communication/articles/10.3389/fcomm.2021.6
27378/full
152. VOWEL EPENTHESIS IN JAPANESE SPEAKERS' L2 ENGLISH,
https://www.internationalphoneticassociation.org/icphs-proceedings/ICPhS2015/P
apers/ICPHS0969.pdf
153. The possible features of natural English pronunciation for Japanese,
https://www.isca-archive.org/isaph_2018/ueno18_isaph.pdf
154. English Pronunciation for Japanese Speakers: Sounds & Practice,
https://www.speakometer.net/blog/english-pronunciation-for-japanese-speakers/
155. The Role and Effect of Katakana Syllabary for Japanese Learners of,
https://www.scirp.net/journal/paperinformation?paperid=128560
156. BoldVoiceの評判・料金｜200日で「アメリカ標準の響く声」になる,
https://dodofuka.com/bold-voice/5797/
157. The effect of speech rhythm and speaking rate on assessment of,
https://www.cambridge.org/core/journals/applied-psycholinguistics/article/effect-ofspeech-rhythm-and-speaking-rate-on-assessment-of-pronunciation-in-a-second-la
nguage/9723A346716F0AE9048A8E736438C519
158. Vowel Length and Intelligibility in English as a Lingua Franca,
https://utppublishing.com/doi/abs/10.3138/jmbs-27209-haslam
159. プレスリリース一覧｜IIBCについて, https://www.iibc-global.org/iibc/press.html
160. 受験の状況 | 英検 | 公益財団法人 日本英語検定協会,
https://www.eiken.or.jp/eiken/about/situation/

英検協会、「統合報告書 2026」を公開,
https://www.eiken.or.jp/association/info/2026/pdf/20260602_info_report.pdf
162. IELTS試験：2026年版完全ガイド - College Council,
https://college-council.com/ja/blog/ielts-exam-complete-guide-2026
163. AC mean by nationality - IELTS,
https://ielts.org/cdn/ielts-downloadable-assets/ielts-research/ielts-research-data/iel
ts-test-taker-performance-data-2024-2025.xlsx
164. What is a good IELTS score? Official averages and what you need,
https://goprep.gg/en/guides/exam/good-ielts-score
165. (PDF) Investigating IELTS Speaking Instructional Needs and the,
https://www.researchgate.net/publication/406053885_Investigating_IELTS_Speaki
ng_Instructional_Needs_and_the_Acceptance_of_WeChat_as_a_WeCWI-Enable
d_Instructional_Tool
166. Frequently Requested Statistics on Immigrants and Immigration in,
https://www.migrationpolicy.org/journal/spotlight/frequently-requested-statistics-im
migrants-and-immigration-united-states
167. Current Foreign-Born Population by State and Congressional District,
https://tracreports.org/tracker/dynadata/2026_12/Current_Foreign-Born.pdf
168. Canadian Immigrants in the United States - Migration Policy Institute,
https://www.migrationpolicy.org/journal/spotlight/canadian-immigrants-united-state
s
169. Explore Foreign-Born and Ancestry Population Data - Transcript,
https://www2.census.gov/about/training-workshops/2023/2023-09-21-ancestry-tra
nscript.pdf
170. Foreign-Born Workers: Labor Force Characteristics - 2025,
https://www.bls.gov/news.release/pdf/forbrn.pdf
171. varieties of workplace marginalization of immigrants to the United,
https://academic.oup.com/sf/article/104/4/1475/8250623
172. How Immigrants Have Dispersed Throughout the Country,
https://www.census.gov/library/stories/2024/04/where-do-immigrants-live.html
173. https://www.bls.gov/news.release/forbrn.htm
174. Immigrants make up the largest share of the population in over 150,
https://www150.statcan.gc.ca/n1/daily-quotidien/221026/dq221026a-eng.htm
175. The Daily — Canada's population estimates: Age and gender, 2026,
https://www150.statcan.gc.ca/n1/daily-quotidien/260923/dq260923a-eng.htm
176. The Daily — Canada's population estimates, fourth quarter 2025,
https://www150.statcan.gc.ca/n1/daily-quotidien/260318/dq260318b-eng.htm
177. Estimates of the number of non-permanent residents by type, quarterly,
https://www150.statcan.gc.ca/t1/tbl1/en/tv.action?pid=1710012101
178. Why have immigrant entry earnings fluctuated widely in recent years,
https://www150.statcan.gc.ca/n1/pub/36-28-0001/2026004/article/00003-eng.htm
179. Portrait of the South Asian Populations in Canada: Diversity and,
https://www150.statcan.gc.ca/n1/en/pub/89-657-x/89-657-x2025007-eng.pdf
180. Portrait of a growing population from the 2021 Census,
https://www150.statcan.gc.ca/n1/pub/75-006-x/2023001/article/00006-eng.htm
161.

BoldVoice Accent Oracle: Speak and we'll detect your ... - Product Hunt,
https://www.producthunt.com/products/boldvoice-accent-oracle
182. Cloud English - YouTube, https://www.youtube.com/@CloudEnglish/videos
183. Which is the best pronunciation app for English in 2025? - YouTube,
https://www.youtube.com/watch?v=FK3IWD2mjB0
184. I Tried 67 AI Language Learning Apps - Here's The Top 9 - YouTube,
https://www.youtube.com/watch?v=l9u7LRNOAYM
185. The Best and Worst Language Learning Apps in 2027 - YouTube,
https://www.youtube.com/watch?v=_w7sK2GYw54
186. Let this go before 2026 if you want confident English - YouTube,
https://www.youtube.com/watch?v=6cnCGeoCFLI
187. Praktika – AI Language Tutor - App Store - Apple,
https://apps.apple.com/pl/app/praktika-ai-language-tutor/id1624701477
188. How to Choose an Accent Reduction Coach (and What It Costs),
https://sandiegovoiceandaccent.com/american-accent-tips/how-to-choose-an-ame
rican-accent-coach-and-what-it-costs
189. Accent Modification - ASHA,
https://www.asha.org/practice-portal/professional-issues/accent-modification/
190. Scope of Practice for Speech-Language Pathology,
https://www.sac-oac.ca/wp-content/uploads/2023/01/scope_of_practice_speech-la
nguage_pathology_en.pdf
191. italki vs Preply (2026): prices, trials & tutors compared - SpeakDuo,
https://www.speakduo.com/tutors/compare/italki-vs-preply
192. italki vs Cambly: The Ultimate Comparison for Learners (2026),
https://www.italki.com/en/blog/italki-vs-cambly
193. Is Accent Reduction Training Worth It? An SLP's Honest Answer,
https://sandiegovoiceandaccent.com/american-accent-tips/is-accent-reduction-trai
ning-worth-it
194. Accent Reduction Toronto: Online 1-on-1 Classes | WizMantra,
https://www.wizmantra.com/ca/accent-reduction-toronto/
195. Accent Reduction for Professionals | Online Sessions - Speak Fluent,
https://www.speakfluent.ca/accent-reduction
196. (PDF) The Efficacy of Focused and Unfocused Written Corrective,
https://www.researchgate.net/publication/369371958_The_Efficacy_of_Focused_a
nd_Unfocused_Written_Corrective_Feedback_on_EFL_Learners'_Grammatical_A
ccuracy
197. Focused versus Unfocused Corrective Feedback (Chapter 14),
https://www.cambridge.org/core/books/cambridge-handbook-of-corrective-feedbac
k-in-second-language-learning-and-teaching/focused-versus-unfocused-corrective
-feedback/9EF2F30F7D7CD42E9FFB8542598BEE77
198. The foundations of accent and intelligibility in pronunciation research,
https://www.researchgate.net/publication/231904462_The_foundations_of_accent
_and_intelligibility_in_pronunciation_research
199. Effective Pronunciation Instruction for Adult ESL Students,
https://www.itbe.org/v_newsletters/article_146230309.htm
181.

Artificial Intelligence‐Generated Feedback for Second Language,
https://www.researchgate.net/publication/391788127_Artificial_Intelligence-Gener
ated_Feedback_for_Second_Language_Intelligibility_An_Exploratory_Intervention
_Study_on_Effects_and_Perceptions
201. (PDF) Computer-assisted pronunciation training: A systematic review,
https://www.researchgate.net/publication/384149490_Computer-assisted_pronunc
iation_training_A_systematic_review
202. (PDF) The effectiveness of automatic speech recognition in ESL/EFL,
https://www.researchgate.net/publication/370012855_The_effectiveness_of_auto
matic_speech_recognition_in_ESLEFL_pronunciation_A_meta-analysis
203. (PDF) Automatic speech recognition and pronunciation learning,
https://www.researchgate.net/publication/394372562_Automatic_speech_recogniti
on_and_pronunciation_learning
204. COMPUTER TECHNOLOGY IN TEACHING AND RESEARCHING,
https://www.cambridge.org/core/journals/annual-review-of-applied-linguistics/articl
e/computer-technology-in-teaching-and-researching-pronunciation/F3E284F01979
4B32D9C888241B8FF9E5
205. An experimental study - Leiden University Scholarly Publications,
https://scholarlypublications.universiteitleiden.nl/download/1887/3721991/1?col=8
1522199570002711
206. Optimizing voice therapy interventions: the application of the ... - PMC,
https://pmc.ncbi.nlm.nih.gov/articles/PMC13152083/
207. Principles of Motor Learning in Treatment of Motor Speech Disorders,
https://gwulf.faculty.unlv.edu/wp-content/uploads/2014/05/Maas-et-al_AJSLP-2008
_PML-tutorial.pdf
208. Motor-based intervention protocols in treatment of childhood apraxia,
https://pmc.ncbi.nlm.nih.gov/articles/PMC4192721/
209. (PDF) Do principles of motor learning enhance retention and,
https://www.researchgate.net/publication/233190318_Do_principles_of_motor_lea
rning_enhance_retention_and_transfer_of_speech_skills_A_systematic_review
210. Summary of the Systematic Review - ASHA,
https://apps.asha.org/EvidenceMaps/Articles/ArticleSummary/5251dcdc-638f-4b7
5-b7b5-ef57cb9f3e85
211. The Impact of Feedback Frequency on Performance in a Novel,
https://pmc.ncbi.nlm.nih.gov/articles/PMC5544402/
212. Investigation of Feedback Schedules on Speech Motor Learning in,
https://pmc.ncbi.nlm.nih.gov/articles/PMC8556735/
213. The Effect of Knowledge of Result Feedback Timing on Speech,
https://www.researchgate.net/publication/334554192_The_Effect_of_Knowledge_
of_Result_Feedback_Timing_on_Speech_Motor_Learning_in_Healthy_Adults
214. A Taxonomy of Voice Therapy - PMC,
https://pmc.ncbi.nlm.nih.gov/articles/PMC6195037/
215. The Effect of Motor Learning Theory to Speech of an ESL Student,
https://jslhd.org/xml/24936/24936.pdf
216. Motor Learning Treatment Therapy - Huskie Commons,
200.

https://huskiecommons.lib.niu.edu/cgi/viewcontent.cgi?article=1813&context=stud
entengagement-honorscapstones
217. Can a Lisp Be Corrected? Treatment Options Explained,
https://topspeech.health/lispspeechclinic/guide/can-a-lisp-be-corrected.html
218. Dose frequency randomized controlled trial for Dynamic Temporal,
https://pmc.ncbi.nlm.nih.gov/articles/PMC10208915/
219. Hello people, are anyone "shadowing" while language learning,
https://www.reddit.com/r/languagelearning/comments/1vvcz42/hello_people_are_
anyone_shadowing_while_language/
220. A motor learning perspective for optimizing intervention intensity,
https://www.researchgate.net/publication/225294877_A_motor_learning_perspecti
ve_for_optimizing_intervention_intensity
221. The Importance of Production Frequency in Therapy for Childhood,
https://www.researchgate.net/publication/49845038_The_Importance_of_Producti
on_Frequency_in_Therapy_for_Childhood_Apraxia_of_Speech
222. A Single-Case Experimental Design Study of Practice Amount and,
https://pubmed.ncbi.nlm.nih.gov/31425660/
223. Practice Parameters That Influence Vocal Motor Adaptation in,
https://sites.bu.edu/stepplab/files/2026/02/aaron-et-al-2026-practice-parameters-th
at-influence-vocal-motor-adaptation-in-altered-auditory-feedback-paradigms.pdf
224. Optimizing L2 phonetic learning | Studies in Second Language,
https://www.cambridge.org/core/journals/studies-in-second-language-acquisition/a
rticle/optimizing-l2-phonetic-learning/1DF617B31C08FE04252E293B83481493
225. Optimizing L2 phonetic learning,
https://www.cambridge.org/core/services/aop-cambridge-core/content/view/1DF61
7B31C08FE04252E293B83481493/S0272263125101447a.pdf/optimizing_l2_pho
netic_learning.pdf
226. Optimizing L2 phonetic learning: Spaced vs. massed training schedule,
https://www.researchgate.net/publication/398876770_Optimizing_L2_phonetic_lea
rning_Spaced_vs_massed_training_schedule
227. The Effectiveness of L2 Pronunciation Instruction: A Narrative Review,
https://www.researchgate.net/publication/271827649_The_Effectiveness_of_L2_P
ronunciation_Instruction_A_Narrative_Review
228. Revisiting the Intelligibility and Nativeness Principles | Request PDF,
https://www.researchgate.net/publication/345637925_Revisiting_the_Intelligibility_
and_Nativeness_Principles
229. Speaking Scoring Guide - ETS,
https://www.ets.org/content/dam/ets-india/pdfs/toefl/speaking-rubrics.pdf
230. The ultimate guide to the OET Speaking sub-test,
https://cdn-aus.aglty.io/oet/pdf-files/OET%20Speaking%20Guide%20Part%201%2
0Linguistics.pdf
231. Speaking sub-test: Assessment criteria and level descriptors,
https://cdn-aus.aglty.io/oet/pdf-files/Speaking%20assessment%20criteria%20and
%20level%20descriptors.pdf
232. Native-speaker norms and International English: a classroom view,

https://www.researchgate.net/publication/228710386_Native-speaker_norms_and
_International_English_a_classroom_view
233. Japanese students' perceptions of varieties of English - ResearchGate,
https://www.researchgate.net/publication/254331037_'If_we_say_English_that_me
ans_America'_Japanese_students'_perceptions_of_varieties_of_English
234. Comprehensibility, Accentedness, and Intelligibility of English,
https://egrove.olemiss.edu/cgi/viewcontent.cgi?article=4403&context=etd
235. https://theses.gla.ac.uk/8932/1/2018chienphd.pdf
236. (PDF) Student Preference in American VS. British English Accents,
https://www.researchgate.net/publication/415562888_Student_Preference_in_Am
erican_VS_British_English_Accents_A_Survey_in_Non-Native_Speakers
237. PhD revisited: Meaning in English - L2 attitudes, choices and,
https://www.scup.com/doi/pdf/10.18261/978-82-15-03074-6-2019-17
238. attitudes towards English reference accents in Spain - ResearchGate,
https://www.researchgate.net/publication/301332194_'British_is_professional_Am
erican_is_urban'_attitudes_towards_English_reference_accents_in_Spain
239. Differences in attitudes towards RP and GA - Diva-Portal.org,
https://www.diva-portal.org/smash/get/diva2:1283648/FULLTEXT01.pdf
240. Best Language Apps With Real-Time Pronunciation Feedback (2026),
https://lingrow.io/blog/best-language-apps-with-real-time-pronunciation-feedback
241. The Attitudes of Australian Students towards English Accents ... - Trepo,
https://trepo.tuni.fi/bitstream/10024/227645/2/KaijomaaInka.pdf
242. English language attitudes in Australia,
https://researchportalplus.anu.edu.au/en/publications/english-language-attitudes-i
n-australia/
243. ELSA Speak for ESL Teachers: 2026 Review - Tahric Teaches,
https://tahricteaches.com/elsa-speak-esl-teachers-review/
244. Developing Bluetooth® Audio Devices,
https://www.silabs.com/documents/public/presentations/Developing-Bluetooth-Aud
io.pdf
245. Bluetooth Audio Latency & Codecs Explained - AudioSolver,
https://audiosolver.com/guides/bluetooth-audio-latency-codecs
246. AVAudioSession.CategoryOptions | Apple Developer Documentation,
https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryopti
ons-swift.struct
247. allowBluetoothA2DP | Apple Developer Documentation,
https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryopti
ons-swift.struct/allowbluetootha2dp
248. Audio over Bluetooth: most detailed information about profiles ... - Habr,
https://habr.com/en/articles/456182/
249. Performance Characterization of the Low Complexity ... - Bluetooth,
https://www.bluetooth.com/wp-content/uploads/2023/07/LC3Characterization_WP.
pdf
250. Phonetics of Fricatives Allard Jongman,
https://kuppl.ku.edu/sites/kuppl/files/documents/publications/Jongman%20OREL%

202024%20Phonetics%20of%20Fricatives.pdf
251. AVAudioSession | Apple Developer Forums,
https://developer.apple.com/forums/tags/avaudiosession/?page=4&sortBy=oldest
252. AVAudioSession | Apple Developer Forums,
https://developer.apple.com/forums/tags/avaudiosession/?page=3&sortBy=oldest
253. Speak: Language Learning - App Store - Apple,
https://apps.apple.com/at/app/speak-language-learning/id1286609883?l=en-GB&p
latform=ipad
254. Problems with voice recognition after updating to iPhone 18 pro,
https://www.reddit.com/r/duolingo/comments/1womyvp/problems_with_voice_reco
gnition_after_updating_to/
255. ELSA Speak - English Learning - App Store - Apple,
https://apps.apple.com/it/app/elsa-speak-english-learning/id1083804886
256. Video calling Lilly is very frustrating. Max's features aren't worth it.,
https://www.reddit.com/r/duolingo/comments/1qjh61s/video_calling_lilly_is_very_fr
ustrating_maxs/
257. PTT Framework has compatibility is… | Apple Developer Forums,
https://developer.apple.com/forums/thread/775256
258. AVAudioEngine | Apple Developer Forums,
https://developer.apple.com/forums/tags/avaudioengine
259. Sound Analysis | Apple Developer Forums,
https://developer.apple.com/forums/tags/soundanalysis
260. iOS 26 - Enhance your app's audio recording capabilities,
https://dev.to/arshtechpro/wwdc-2025-ios-26-enhance-your-apps-audio-recordingcapabilities-h7e
261. Enhance your app's audio recording capabilities - WWDCNotes,
https://wwdcnotes.com/documentation/wwdc25-251-enhance-your-apps-audio-rec
ording-capabilities/
262. iOS26 AirPods Studio Quality Recording : r/ios - Reddit,
https://www.reddit.com/r/ios/comments/1nk70o4/ios26_airpods_studio_quality_rec
ording/
263. AVInputPickerInteraction | Apple Developer Documentation,
https://developer.apple.com/documentation/avkit/avinputpickerinteraction
264. routeChangeNotification | Apple Developer Documentation,
https://developer.apple.com/documentation/avfaudio/avaudiosession/routechange
notification
265. AVAudioSession.RouteChangeReason - Apple Developer,
https://developer.apple.com/documentation/avfaudio/avaudiosession/routechanger
eason
266. ELSA Speak - English Learning - Ratings & Reviews - App Store,
https://apps.apple.com/ca/app/1083804886?see-all=reviews&platform=iphone


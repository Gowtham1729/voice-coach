# Gemini report: product strategy and market research (text copy)

> Text extracted automatically from [gemini-1-report.pdf](gemini-1-report.pdf) so it can be searched. The PDF is the source of truth: the big review table and the three charts (prices, language ranking, research effect sizes) read badly here, so check the PDF for those.

Product Strategy and Market Research
Brief for Ichido
Ichido enters a mobile language-learning app sector estimated at $1.54 billion in 2025 (+18.8%
year-over-year across 327 million downloads, according to Business of Apps), where
AI-powered speaking tools are scaling rapidly—OpenAI-backed Speak alone passed $100
million in annualized revenue—yet no major app unites custom-phrase rehearsal, trustworthy
phoneme-and-prosody diagnostics, and zero-cloud privacy1. Across late-2025 and 2026
reviews of ELSA Speak, Speak, Praktika, BoldVoice, Duolingo, Babbel, and Busuu, headline store
ratings remain high (4.5–4.8 stars) while masking widespread anger over trial-to-annual billing
traps, 5–10 second cloud-processing freezes, unreliable microphone capture, and scoring
engines that swing between rubber-stamping errors and rigidly penalizing comprehensible
accents5. Your core premise—an iOS-first, privacy-first app where learners record phrases they
choose, compare directly against a reference, and get instant on-device feedback—targets an
unserved whitespace validated by both app-store complaints and peer-reviewed
pronunciation science4.
Because industry data cited by MobiLoud indicates Apple’s App Store generates roughly 70%
of global mobile app consumer spending despite iOS holding 28%–31% of worldwide mobile
web traffic in 2026 (StatCounter), launching English-first on iPhone delivers strong unit
economics—provided acquisition focuses on high-iOS learner markets such as Japan (61.4%
iOS), Taiwan (56.3%), Canada (64.4%), the United States (59.8%), Australia (62.2%), the United
Kingdom (50.8%), and affluent Northern/Western Europe rather than Android-dominated
volume markets like India (6.3% iOS) or Brazil (20.6%)12. After English, a weighted iOS-first
speaking opportunity model ranks Spanish, French, Japanese, German, Mandarin Chinese,
Korean, Italian, and Arabic as the top eight expansion languages, with Brazilian Portuguese as
a pragmatic engineering-velocity alternative to Arabic13.
Three practical caveats should shape Ichido’s architecture and expectations from day one.
First, Apple’s native iOS 26/27 SpeechAnalyzer framework enables zero-cost, offline on-device
transcription across 22 initial locales (verified August 2026), but it performs transcription only
and does not output phoneme-level pronunciation scores or pitch alignment; achieving ELSAor BoldVoice-grade diagnostics locally requires pairing on-device Apple Neural Engine /
CoreML speech models with local acoustic alignment and fundamental-frequency (F0) pitch
tracking4. Second, peer-reviewed meta-analyses confirm automatic speech recognition (ASR)
improves vowel and consonant accuracy reliably (g = 0.69 overall) while exerting only a small
effect on stress, rhythm, and intonation—requiring Ichido to pair explicit phoneme cues with
simplified visual pitch contours and shadowing loops20. Third, because YouTube dynamically
paginates comment threads and storefront review pages omit individual numeric star badges
or years on some Apple listings, all verbatim dates and star counts are reported strictly as
verified in source listings, supplemented by parallel Reddit learner discussions where YouTube
comments are truncated25.

App Store and Google Play Review Analysis
Across all seven competitors, 4.5–4.8 star App Store and Google Play averages conceal steep
dissatisfaction among subscribers who hit billing walls or speech-recognition failures. Where
third-party review portals exist, frustration surfaces sharply: on Trustpilot, ELSA Speak held a
2.4/5 score across 32 reviews in October 2026 and 73.0% one- and two-star reviews across 37
entries by November 2026 (a small, self-selected sample compared with 1.03 million Google
Play reviews, yet overwhelmingly focused on trial charges and cancellations)8. The table below
compiles praise, complaints, verbatim quotes, ratings, and pronunciation-accuracy findings
from Google Play, App Store, and learner community reviews from late 2025 through
December 2026 (noting where Apple’s storefront omits the calendar year on recent-cycle
listings or omits per-review numeric star tags unless typed by the reviewer, and flagging earlier
2025 reviews where relevant).
App & Store
Ratings (2026)

Most Common
Praise

Most Common
Complaints
(Example Quotes
& Ratings)

Pronunciation
Feedback
Accuracy Verdict

ELSA Speak

Detailed
sound-by-sound
English phoneme
breakdown; clear
articulation tips;
choice of US/UK/AU
accent models;
IELTS speech
analyzer; ad-free
drills. "every sound
of every word is
perfectly
described" — Elza
G, Dec 8, 2026
(Google Play)8.

Trial-to-annual
billing traps and
broken Premium
activation; 5–10s
processing freezes;
degraded AI tutor;
cannot reset
completed courses;
confusing Pro vs.
Premium tiers. "I
paid for an ELSA
Speak Premium
subscription, but I
still cannot access
the premium
features" — Ibrahim
Rzayev, Nov 30,
2026 (Google Play);
"The AI Tutor
lessons are terrible
and practically
useless... I can't
reset my progress"

High phoneme
precision, uneven
calibration.
Strongest for
isolated sounds and
IPA drills, but weak
on connected
speech and
intonation; a 2026
IELTS user noted
ELSA even failed
Cambridge
Dictionary audio
(r/IELTS), educators
flag mixed-accent
penalties34, and
longtime Reddit
comparisons note
overly generous
85%–91% "native"
ratings alongside
strict false
negatives6.

App Store: 4.7–4.8
(116K)
Google Play:
4.5–4.6 (1.03M)
Trustpilot: 2.4
(32–37)
8

— Anton Chinkov,
Nov 15, 2026
(Google Play); "No
cancellation about
thier plan and no
notification" (1 star)
— Crisper Reyes,
May 3, 2025 (App
Store PH)5.
Speak
App Store: 4.8 (64K)
Google Play:
4.7–4.8 (128K)
25

Praktika
App Store: 4.7

High-volume
speaking from
lesson one;
manageable 10–15
min lessons;
hands-free mode;
voice playback;
rapid confidence
gains. "You speak
the words and the
app will give you
feedback and I love
it!" — Rosalyn
Mulder, Feb 21,
2026 (Google Play);
"8 days on this app
and I'm forming
sentences with
confidence" —
Chuck_Ellis, Apr 30
(year omitted, App
Store US); "5 stars"
— Kawaiilover3472,
Sep 4 (App Store
US)25.

Paywall after a
single free lesson;
AirPods/mic pickup
failures and rigid
lesson timers;
repetitive drills at
B2+; bot-like
leagues; misleading
social ads. "sadly
turns out I only had
one free lesson,
and the rest I had to
get a premium
subscription for" —
Lezly Orellana, Oct
11, 2025 (Google
Play); "Frequently it
just doesn't register
that I'm even
speaking" —
Meepmeepjshbbruf
n, Aug 3 (App Store
US); unadjustable
timer resets
exercise after 3
misrecognitions —
I.Kra, Oct 25 (App
Store AT)25.

Phrase-level only;
overly forgiving.
Users praise fast
transcription
("dead-on", Dan S,
Feb 202538), but
Speak makes no
claim of per-sound
scoring32.
Third-party
reviewers
(SpeakDuo,
LanguaTalk,
YouTube reviewer
Loïs Talagrand) note
drills pass
mispronounced
words and reversed
word order and
offer no accent
target choice6.

Engaging 24/7
roleplays with AI
avatars;

Push-to-hold mic
friction;
disconnects and

Weak for
systematic
pronunciation.

(165K–167K)
Google Play:
4.6–4.7 (1.4M)
Trustpilot: 16.2%
1–2 star (2.7K)
42

BoldVoice
App Store: 4.8 (54K)
Google Play: 4.6
(13K)
7

full-sentence
speaking without
judgment;
adjustable tutor
speed and
strictness;
responsive support.
"Real conversations,
no bull" —
jespy19-06, May 5
(year omitted, App
Store US)42.

distorted/"demonic"
audio glitches;
chaotic lesson
progression;
missing trials or
annual lock-in;
native-language
help paywalled. "AI
makes many
mistakes... There
was no free trial
period offered so
I'm stuck with this
faulty program for a
year" — Brian Otto,
Dec 4, 2026
(Google Play); "I
would give it zero
stars if I was able"
— j.kim <3, Nov 12
(App Store UK)27.

Gives general
conversational
feedback rather
than phoneme
scores32. "either
accepts what
you've said, or
interpret it as
something else, but
it would not help
you to correct your
pronunciation" —
Cheong Li, Sep 17
(App Store UK). AI
tutors themselves
mispronounce
basic Japanese
words (駅, 友達)
(App Store SG)27.

Human Hollywood
dialect coaches
demonstrating
tongue/lip
placement;
L1-personalized
curriculum;
record-and-compa
re playback;
Practice My Text;
unlimited daily use.
"the most sensitive
in detecting
mispronunciations"
(5 stars) —
iSpeakMyMind4Rea
lz, Dec 26, 2025
(App Store US); "I
record myself
sometimes 30

High $150/yr cost
and annual-only
mobile lock-in; no
free tier beyond 1–2
days; broken in-app
cancellation
charges;
post-update
scoring lag; ignores
AirPods mic;
insecurity-driven
Accent Oracle ads.
"unsubscribed IN
THE APP... they
definitely charged
me $149.00" —
Tudas, Nov 19, 2026
(Google Play); "too
expensive and you
have to subscribe

Stricter than ELSA,
yet inconsistent.
Uses
phoneme-level
GOP green/red
coding (Hayter,
202648). Praised for
sensitivity, but
users report
persistent false
negatives after
correcting a word10
and false positives:
"Careful or
deliberately bad
reading got the
same score: 80+" —
Dawid Minkmar,
Nov 16, 2026
(Google Play).

Duolingo
(Speaking & Video
Call with
Lily/Falstaff)
App Store: 4.7
(5.7M)
Google Play:
4.7–4.8 (52.7M)
50

Babbel (& Babbel
Speak)
App Store: 4.7
(759K)
Google Play: 4.6

times" (5 stars) —
Ivonne - Ecuador,
Mar 31, 2025 (App
Store US)10.

for a year" (1 star) —
Srfqoon, Aug 17,
2025 (App Store
MY); AirPods mic
bypassed (1 star) —
Hunter panther
(App Store US)7.

Academic review
cautions Just Speak
ASR misses
speech7.

Unmatched daily
habit loop; free
core entry; Video
Call with Lily (and
guided coach
Falstaff, added Jan
202652) offers
low-stakes spoken
warm-ups tied to
course vocab and
cross-call
memory53.

Energy meter
replacing Hearts
(~2–3 free lessons);
post-lesson reward
clutter; Lily cuts
users off, drops
audio, or loses
post-call
corrections; robotic
AI voices in tonal
languages; steep
Max pricing (now
migrating Video Call
into Super41).
"keeping it at one
star... gamification
of learning doesn't
help with retention
at all" (1 star) — Alex
Beattie, Sep 16,
2026 (Google Play);
"Lily just cuts me off
halfway... does not
caught 70% of
things I say"
(r/duolingo)51.

No true
pronunciation
scoring. Standard
speaking prompts
check device
speech-to-text
output (prone to
Android
mic-permission
bugs) and are
widely cited as
overly lenient
("Mumble
something in the
neighborhood and
you usually pass"60)
yet randomly reject
single words like
flach or hockey61.
Video Call checks
meaning only, with
zero sound-level
scoring55.

Linguist-built
courses tailored to
your L1; clear
grammar tips;
studio native audio;
spaced review; zero
gamification;

Chronically flaky
speech recognition
on short words;
Babbel Live closed
for individuals (Jul
2025); Babbel
Speak stuck in

Unreliable binary
prompt-check.
Uses
generic/Google STT
(breaking on
de-Googled
Android72); Reddit

(1.13M)
Trustpilot: 4.0
(33.6K; 6% 1–2 star)
9

Busuu
App Store: 4.7
(102K)
Google Play:
4.6–4.7 (1.27M)
74

$299.99 Lifetime
option. "zero
gamification or
extortion, just solid
lessons" (3 stars
overall) — Ruaira
Morgan, Feb 11,
2026 (Google
Play)9.

scripted
mobile-only beta;
no audio
slow-down; 14
languages only (no
Asian/Arabic);
A2–B1 ceiling.
"monosyllabic
words (many
languages), it
doesn't register
them... giving the
app 3 stars for
stressing me out" (3
stars) — Ruaira
Morgan, Feb 11,
2026 (Google Play);
"my partner (native
speaker)... was also
marked incorrect
for nearly
everything" —
Charles Foster, Feb
25, 2025 (Google
Play)9.

testers report
native speakers
failing ~40% of
speaking items
(r/babbel) while an
independent
reviewer passed a
line by coughing71.
Functions only as a
nudge to speak
aloud, not a
pronunciation
coach71.

CEFR A1–C1
structure with
cultural insights;
real-speaker videos
showing mouth
movements;
native-speaker
Community voice
corrections.
"submit audio or
text responses...
and receive
feedback from
native speakers" (5
stars) — drays720,
Nov 21 (year

Aggressive ads
before every lesson
and 10+ upsell
popups;
annual-only mobile
billing prompts;
Premium Plus AI
Conversations
missing for
Japanese/Korean;
cannot hide
romanization; no
dark mode. "ads to
buy premium are
egregiously in your
face, popping up at

Helpful human
nuance;
hallucinated AI
drills. Community
audio corrections
provide genuine
human ears
(though delayed
and occasionally
inaccurate32),
whereas automated
AI Speaking
Practice draws
fierce backlash for
fabricated phonetic
tips ("randomly

omitted, App Store
US)74.

least 10 times per
lesson" — David
Drinn, Aug 9, 2025
(Google Play); "wish
it had an AI
conversation for...
Japanese" —
neiskfvaos, Jul 24
(App Store US)74.

generated AI
nonsense...
worsens
pronunciation",
r/Busuu)77.

Comparing 2026 annual subscription prices against actual pronunciation and privacy
capabilities reveals a tight competitive cluster—and a clear opening for Ichido.

Cross-App Synthesis: Rating Drivers, Pricing Elasticity, and Unbuilt
Features

Across all seven apps, 1- and 2-star reviews cluster around four recurring product and
business failures rather than missing content volume. First and most damaging is subscription
entrapment: seven-day trials auto-converting into 100–170 annual charges without reminders,
broken in-app cancellation flows, slow or unresponsive customer support, and glitches where
paid plans fail to unlock premium features (documented across ELSA Speak, BoldVoice,
Praktika, Duolingo, and Babbel)7. Second is voice-capture friction: cloud processing stalls
lasting 5–10 seconds (ELSA), ignored or unreliable Bluetooth/AirPods microphones (BoldVoice,
Speak), OS speech-permission deadlocks (Duolingo, Babbel), and stressful push-to-hold
recording buttons or rigid countdown timers (Praktika, Speak)5. Third is broken scoring
credibility, where learners catch an app passing coughs or deliberate errors (Babbel, Duolingo,
Speak, BoldVoice) or get trapped in false-negative loops after fixing a word (BoldVoice, ELSA)7.
Fourth is hostile free-tier friction, seen in Duolingo replacing Hearts with an Energy cap (~2–3
lessons), Busuu serving ads before every lesson, and Speak and BoldVoice locking access after
one lesson or two days7.
By contrast, 5-star reviews consistently celebrate four positive triggers. Learners reward
audible self-correction on stubborn sounds—such as BoldVoice reviewers reporting
noticeable breakthroughs on English TH, R, and vowel contrasts within three days81. Equally
powerful is judgment-free infinite patience, with reviewers noting that no human teacher can
match a patient machine while they record and compare a single word 30 times until mouth
mechanics click10. Side-by-side record-and-compare playback, clear tongue/lip placement
demonstrations, and bite-sized 10–15 minute daily sessions grounded in practical phrases
complete the 5-star pattern10.
Pricing and free-tier sentiment exposes clear willingness-to-pay guardrails. Users balk
sharply at 140–170/year (20–30 month-to-month), especially when mobile paywalls omit
monthly options and demand full-year prepayment upfront7. Reviewers explicitly cite 10–
12/month on a flexible monthly plan—or a transparent one-time lifetime purchase, as praised
on Babbel ($299.99) and ELSA’s legacy lifetime tier—as fair value, provided they can evaluate
core functionality without handing over a credit card first9.
Synthesizing cross-app complaints surfaces six high-demand capabilities that competitors
either lack or botch:
1. Custom phrase and real-world script coaching across languages: Learners praise
BoldVoice’s English-only Practice My Text and complain that other apps lock them into
premade or childish sentences instead of letting them drill real meeting lines, personal
vocabulary, or everyday speech10.
2. Word-level isolation and 2–3 word micro-looping: ELSA users explicitly ask to tap and
drill one troublesome word without replaying an entire sentence, while dedicated
shadowers manually splice 2–3 word loops in desktop editors like Audacity80.
3. Adjustable reference speed and selectable regional accents: Babbel and Duolingo
users ask to slow native audio to hear liaisons and connected speech, while ELSA, Speak,
and Praktika users ask for regional voice options (British/Australian English, Latin
American vs. Spain Spanish) instead of a single rigid standard6.
4. Accessible, low-friction study controls: Repeated requests include dark mode (Busuu,

ELSA), toggling off romanization in non-Latin scripts (Busuu), audio-only/no-reading
practice for dyslexic learners and commuters (Speak, Praktika), disabling countdown
timers (Speak), resetting course progress (ELSA), and reliable AirPods mic capture
(BoldVoice, Speak)8.
5. Cross-session error memory and longitudinal voice history: Learners want apps to
remember recurring weak sounds across weeks, weave them back into new contexts,
and retain before-and-after audio so they can hear tangible improvement over time35.
6. True zero-cloud voice privacy: Every major incumbent relies on cloud voice
processing—BoldVoice’s privacy policy explicitly states it stores voice samples "to
improve our machine learning models", while ELSA’s consumer iOS app and Duolingo link
user content and usage telemetry to personal identifiers8. None of the seven incumbents
deliver fully on-device pronunciation analysis.

YouTube Creator Reviews, Proven Practice Methods,
and Viewer Wishlist
Over the last 18 months (mid-2025 through December 2026), YouTube language reviewers
have turned decisively skeptical of all-in-one gamified apps, steering viewers toward
specialized speaking workflows and scrutinizing whether 100–170/year AI apps beat modular
stacks or general-purpose voice AI (ChatGPT, Gemini, Grok)85.

What Creators Recommend (2025–2026)
Experienced reviewers rarely crown a single winner, instead matching apps to specific
bottlenecks (noting that several creators run competing products or affiliate links, which
warrants weighing their technical critiques separately from promotional picks). In Which is the
best pronunciation app for English in 2025? (36K views), language teacher Big Languages
(developer of the Spoken app) rated BoldVoice and Pronuncia ahead of ELSA Speak, TalkPal,
and Loora for phonetic instruction, and separately criticized onboarding dark patterns and
beginner chatbot weaknesses in Unbiased and detailed Praktika review (35K views)97. Polyglot
reviewer Loïs Talagrand (who promotes a lower-cost alternative, Island Koala) evaluated 67
tools in I Tried 67 AI Language Learning Apps - Here's The Top 9 (142K views) and cautioned in
Speak App Review (And A Cheaper Alternative) (42K views) that while Speak lowers
psychological barriers to speaking, its lenient speech recognition and cost are key
drawbacks; his January 2025 interview with pronunciation scholar Dr. Tracey Derwing
reinforced that apps assist practice but cannot fully replace calibrated human feedback26.
Among broader-audience channels, Brian Wiles (The Best and Worst Language Learning Apps
in 2027, 397K views) recommends combining purpose-built tools—Pimsleur or Language
Transfer for daily spoken habits, Anki for vocabulary, Langua for AI conversation, and Preply for
live human tutoring—over gamified streak apps86. Cloud English (Luke Priddy) (Testing the
Top 6 AI English Learning Apps with Free Features, 268K views; The Perfect Shadowing Tool?,
8.3K views; The World's Best AI Pronunciation Tool) highlights how dubbing-style scene
imitation with immediate playback scoring can be one of the most engaging ways to fix
pronunciation, while Evan Edinger (Duolingo Isn't 'Free' Anymore — Lily Told Me Why, 428K

views) and Ramiroy (Is Duolingo Still Worth It in 2026?, 73K views) document growing
disillusionment with paywall expansion on Duolingo85. Head-to-head reviews (Tom Maxwell, The
Lakhan Damani, Praktika 2026 review) consistently split the market in two: ELSA and BoldVoice
for sound precision, versus Praktika, Speak, and Langua for conversation—leaving custom
phrase-level prosody and phoneme accuracy largely unaddressed105.

Practice Methods Accent Coaches and Self-Taught Learners Say
Actually Work
Across 2025–2026 accent-coaching and self-improvement videos—including Accent’s Way
English with Hadar (Let this go before 2026), Rachel’s English (How To Speak American
English), Fluent American (Accent App Live Preview; Real Conversations to Shadow), English
Hacks with Katlynn (American Base Posture), Rodica – The Foreign Sun (4 Best Ways to
Improve Pronunciation; Overcome Accent Anxiety), Javier Speaks (How to do Shadowing
Correctly), English with Liz (British Accent Shadowing), and Kendra’s Language School (300
English Phrases Shadowing)—four practical methods stand out:
1. Focused Micro-Shadowing on Comprehensible Speech: Coaches caution against
mindlessly shadowing fast, unfamiliar audio, which encourages robotic mimicry88.
Effective shadowing targets short, understood dialogues—focusing explicitly on stress,
linking, weak forms, schwa reductions, and pitch, repeating slowly before matching
native pace, and looping 2–3 stumbling words until smooth88.
2. Self-Recording and A/B Model Comparison ("The Ben Franklin Exercise"): Rachel’s
English, Fluent American, and self-taught speakers repeatedly emphasize that learners
"always sound better in our mind than actually"88. Analyzing a short native clip for flap Ts,
word links, and pitch turns, recording an imitation, comparing it back-to-back against the
original, and archiving takes over weeks is widely cited as the highest-leverage self-study
loop93.
3. Perception-First Ear Training with Minimal Pairs: Accent coaches and widely upvoted
Reddit critiques (Why most accent training advice on YouTube is actually making you
worse) warn that repeating words you cannot distinguish auditorily only entrenches
errors; training minimal pairs (ship/sheep, bit/beat, thin/fin) must precede high-volume
production28.
4. Articulatory Mechanics, Voice Placement, and Prosody: Katlynn (mouth, lip, tongue,
and throat base posture) and Fluent American (placement, breath, pitch, and vowel
contrast) stress that physical resonance and sentence melody transform clarity far faster
than isolated consonant drills—while Hadar emphasizes aiming for clarity and
confidence, not accent erasure28.

Top Viewer Comments: What Learners Wish Apps Did
Because YouTube dynamically loads most comments behind client-side pagination, visible top
comments from 2025–2026 review videos were cross-referenced with parallel Reddit learner
threads. Six wishes recur unmistakably:
● Let users test the app for 5 minutes without a credit card: Top comment on Cloud
English’s Top 6 AI Apps review: "I agree with you, it would be nice to be able to try it at

●

●

●

●

●

least 5 minutes, before entering our credit card. Nobody wants to enter a credit card in a
App you don't have the chance to see in action."85.
Drop dark patterns and bad-faith paywall traps: Top comment on Big Languages’
Praktika review: "Seriously? That's such a dark pattern. I'm not going to support a
company that acts in bad faith like that."98, echoed by top comments on Evan Edinger’s
Duolingo review lamenting the erosion of accessible free tiers104.
Provide a genuine audio-only / no-reading speaking mode: Top comment on Loïs
Talagrand’s Speak App Review: "I wanna app that has no reading. Because I don't really
care if I can read Spanish. I only want to be able to speak it. I'm dyslexic and have a
problem with letters being in the right order"26.
Turn personal weak words into real-world speaking sentences: Top comment on
Talagrand’s 67 AI Apps review: "It would be great of one app, could test your knowledge
of vocabulary, by giving you random words and ask if you know them, and then integrate
the ones you don't know in real world conversation examples."99.
Respect adult learners with user-chosen content over childish cartoons: Top
comment on Brian Wiles’s Best & Worst Apps: "Duolingo... fun??? I hate those animations
and 'silly' phrases"86, echoed in karteto’s late-2026 app-founder tier list urging users to
"pick apps that let you decide what you learn, not apps that lock you into their track"116.
Explain how to fix a sound rather than merely flagging errors red: Frequently voiced
across Reddit pronunciation communities ("The problem with an app is it will tell you
you're wrong but not tell you why you're wrong and how to correct it",
r/EnglishLearning)28.

Demand by Language and Country, iOS Share, and Top
8 Post-English Languages
Global mobile language-learning app revenue reached an estimated $1.54 billion across 327
million downloads in 2025 (+18.8% YoY, Business of Apps, June 2026), operating within a
broader language-learning market estimated at $16 billion in 2026 (projected to reach $46.2
billion by 2035 at a 12.7% CAGR, Global Market Insights, October 2026; scope definitions vary
across market-research firms)1. Regional app revenue remains heavily concentrated in North
America (~40%), Europe (~30%), and Asia-Pacific (~23%, fastest CAGR alongside Middle
East & Africa)118.

Where Speaking Demand Intersects High iPhone Share
English dwarfs every other language globally—#1 studied in 154 of 194 countries (79%) in the
2025 Duolingo Language Report (published December 2025, covering October
2024–September 2025), 46.3% of combined top-12 Duolingo registrations (275.9 million;
Cervantes Institute 2026 report, counting course registrations rather than unique learners),
43% of global paid 1-on-1 speaking lessons on Preply (49% in Europe), and #1 most searched to
learn in 63 of 136 countries (Word.tips, November 2026)15.
However, install volume and iOS subscription revenue split sharply by geography.
High-volume English markets like Indonesia (5,095.2 Google searches per million

population—the highest globally), Vietnam (where ELSA Speak reports 10M+ downloads out of
its vendor-claimed 40M–90M+ global base across regional marketing pages), India, and Brazil
are overwhelmingly Android (India 6.3% iOS, Indonesia 17.7%, Brazil 20.6%, StatCounter
Jan–Sep 2026 via MobiLoud)13. For an iOS-first product, Apple’s monetization concentration is
decisive: despite holding roughly 31.3% of global mobile web traffic in Jan–Sep 2026 (27.9% in
November 2026), industry analyses cite Apple’s App Store as capturing 70% of all mobile app
consumer spending and 65% of premium ($600+) smartphone sales12. Note that
StatCounter country shares fluctuate seasonally around autumn iPhone launches (for example,
Saudi Arabia ranged from 20.8% to 52.3% across 12 months14), so multi-month averages
provide a safer planning baseline.
Consequently, Ichido’s highest-leverage English launch markets are:
● Japan (61.4% iOS) — #1 globally in average time spent on Duolingo, #1 polyglot nation,
2,991.2 English searches/1M pop, and a core paid revenue pillar for both Speak and
ELSA13.
● Taiwan (56.3% iOS) and South Korea (32.4% iOS) — major high-ARPU East Asian
markets where Speak scaled its earliest paid subscriber base13.
● Immigrants and international professionals in the US (59.8% iOS), Canada (64.4%
iOS), Australia (62.2% iOS), and the UK (50.8% iOS) — BoldVoice’s primary commercial
segment, where clear workplace English carries direct salary ROI13.
● Singapore (43.2% iOS), Malaysia (42.5% iOS), and Northern/Western Europe —
including Denmark (62.5%), Switzerland (56.7%), Sweden (55.1%), the Netherlands
(35.9%), Germany (35.5%), Italy (35.1%), and France (34.5%)13.
To rank the top 8 languages to build after English, we constructed a transparent Composite
iOS-First Speaking Opportunity Score (0–100) synthesizing four weighted factors: 35%
Digital Learner Scale (Cervantes Institute 2026 Duolingo registrations), 25% Paid Speaking
Demand (Preply global and North America tutor share), 25% iOS Learner-Market
Monetization Fit (estimated iOS share across primary foreign-learner geographies from
StatCounter Jan–Sep 2026), and 15% Pronunciation Coaching Intensity (a qualitative 1–5
pedagogical score reflecting tonal, pitch-accent, vowel, or orthographic friction)13.

Ranked Top 8 Languages to Add After English (With Evidence)
1. Spanish (Composite Score: 92.8) — The clear first post-English priority. Spanish ranks
#2 globally on Duolingo (72.0 million registered users, 12.1% share) and #1 studied in 26
countries, spanning top iOS-majority Anglophone and Nordic markets (US 59.8% iOS, UK
50.8%, Australia 62.2%, New Zealand 48.8%, Sweden 55.1%, Denmark 62.5%)13. On Preply,
Spanish leads all North American paid speaking demand at 25% (ahead of English at
24%) and holds 13% globally, while 76% of US foreign-language students and ~24.1–24.6
million formal learners globally study Spanish15. Pronunciation demand centers on
alveolar tap vs. trill (/ɾ/ vs. /r/), crisp vowels, and connected speech—with strong user
demand for regional Latin American vs. Castilian voice options89.
2. French (Composite Score: 73.0) — #3 globally on Duolingo (52.4M users, 8.8%), #1
studied in 12 countries—anchored by Canada, the highest-iOS major market at 64.4%
iOS—and #2 in 60 countries13. French ranks #2 in EU lower-secondary schooling (30.3%,
Eurostat) and #3 on Preply (9% North America, 8% global)15. French also exhibits
exceptionally high pronunciation-coaching intensity: nasal vowel contrasts,
front-rounded vowels (/y/ vs. /u/), uvular /ʁ/, silent endings, and liaisons strongly reward
audio-first modeling and variable playback speed90.
3. Japanese (Composite Score: 56.0) — Overtook German in Duolingo’s 2025 report to
claim #4 globally (35.6M users, 6.0%) and leads Preply in growth rate (one-third faster
than the average language; 4% North America, 3% global)15. Word.tips (November 2026)
shows Japanese is the #1 most searched language in Australia (62.2% iOS) and South
Korea and #2 in the US (59.8% iOS) and Canada (64.4% iOS), reinforced by demand in
Taiwan (56.3% iOS)13. Competitive gaps are wide: Babbel lacks Japanese entirely, Busuu
lacks Japanese AI speaking, Praktika’s AI mispronounces everyday words (駅, 友達), and
empirical CAPT research shows visual F0 pitch-contour training meaningfully improves
Japanese pitch-accent and durational contrasts20.
4. German (Composite Score: 51.1) — #5 on Duolingo (35.4M users, 5.9%), #4 globally on
Preply (5%), #2 in EU upper-secondary schools (20.2%), and the #1 most searched
language in 16 countries—second only to English worldwide in Word.tips’ November
2026 study, including Denmark (62.5% iOS)13. Career and migration demand across
DACH (Switzerland 56.7% iOS, Germany 35.5% iOS) and Western Europe pairs cleanly
with discrete segmental coaching targets such as umlauts, dorsal fricatives, and
word-final obstruent devoicing13.
5. Mandarin Chinese (Composite Score: 50.9) — Despite sitting #8 in total Duolingo users
(23.3M, 3.9%), Mandarin is the #1 fastest-growing language in 12 countries (including
France, Germany, Spain, South Korea, Mexico, and Brazil) and #2 fastest-growing in the
US15. Preply reports Mandarin learners put in the most study hours of any language (4%
North America, 3% global)16. Mandarin has the highest pronunciation-coaching need on
this list: lexical tones alter meaning entirely, users actively warn against learning tonal
languages on Duolingo’s robotic voices, and visual pitch-contour overlays paired with
tone minimal pairs directly solve a major learner bottleneck58.

6. Korean (Composite Score: 47.1) — Passed Italian to reach #6 on Duolingo (27.0M users,
4.5%) and ranked #2 fastest-growing across seven countries in 2025, alongside +13%
above-average growth on Preply (3% North America, 1% global)15. Korean is the #2 most
searched language in Japan (1,040.3 searches/1M pop in a 61.4% iOS market) and #1
searched across nine Asian markets including Singapore (43.2% iOS)13. Like Japanese,
Korean is absent from Babbel and missing AI conversation on Busuu, while its three-way
stop contrasts and assimilation rules benefit heavily from explicit phoneme cues70.
7. Italian (Composite Score: 46.9) — Tied with Korean on Duolingo (27.0M users, 4.5%,
#7), ranked #3 globally for most serious learners by Duolingo study time, and tied at
4% global share on Preply (3% North America)15. Italian is the #1 most searched language
in Switzerland (56.7% iOS) as well as Argentina, Chile, and Uruguay, supported by
high-ARPU travel and heritage demand across North America, the UK, and Australia13.
Geminate (double) consonants, mid-vowel contrasts, and expressive intonation offer
high coaching value with lower engineering complexity than non-Latin scripts.
8. Arabic (Composite Score: 41.8; Engineering-Velocity Alternative: Brazilian
Portuguese, 38.8) — Arabic appears small on Duolingo (#12, 8.5M) because gamified
courses struggle with diglossia and right-to-left script rendering15. On Preply—where
learners pay to speak—Arabic jumps to #4 in North America (5%) and 4% globally, and
ranks #2 in growth (+15%)16. Google search interest doubled from 7 to 14 countries
where Arabic is #1 (November 2026), led by Gulf hubs such as Saudi Arabia (31.7%
12-month average iOS share, peaking at 52.3%) and the UAE (560.1 searches/1M pop,
though heavily Android at 19.9% iOS on mobile web traffic), while Global Market Insights
forecasts Middle East & Africa as the fastest-growing language-learning region through
203514. Engineering trade-off: Serving Arabic well requires dialect selection (MSA vs.
Levantine/Egyptian/Gulf) and RTL layout engineering. If Ichido wants faster
time-to-market using Apple’s built-in iOS 26 SpeechAnalyzer locales, Brazilian
Portuguese (#9 at 38.8; 14.8M Duolingo users, #1 fastest-growing in China and India and
#2 in Japan [61.4% iOS] and South Korea, supported natively as pt_BR on iOS 26) is a
logical substitute for slot #8 before tackling Arabic15.

What Learning Research Says Works
Second-language acquisition and computer-assisted pronunciation training (CAPT) research
establish two foundational principles that run counter to most commercial apps. First,
pronunciation scholars strongly favor the Intelligibility Principle (helping listeners understand
speech easily) over the Nativeness Principle (erasing an L2 accent), which adults seldom
attain and which produces demoralizing false penalties—even though 63% of historical studies
and commercial leaders like BoldVoice and ELSA still frame outcomes around "native-like"
scores7. Second, pronunciation is a perceptual-motor skill with a well-documented transfer
gap: meta-analyses confirm pronunciation instruction works reliably (Lee, Jang & Plonsky, 2015,
k = 86: d = 0.80 between-group, d = 0.89 within-group) and ASR-based CAPT achieves a solid
medium-to-large overall effect (Ngo, Chen & Lai, 2024, ReCALL, k = 15: g = 0.69), but gains on
controlled read-aloud tasks overstate real-world speaking performance unless learners

progress toward variable phrases, fading feedback, and connected speech23.

Practice Methods and Feedback Types: Supported vs. Unsupported
by Research
What the Research Supports:

● Explicit, phoneme-level corrective feedback with articulatory cues: Ngo et al. (2024)
found ASR paired with explicit corrective feedback achieves a large effect (exceeding
indirect dictation), especially on vowels and consonants11. Feedback is most effective
when it identifies which phoneme diverged and how to adjust tongue, lip, or voicing
placement, prioritizing errors that affect intelligibility48.
● Simplified visual pitch contours (F0) paired with audio: Because ASR alone yields only
a small effect on suprasegmentals (stress, intonation, rhythm)23, adding schematic
fundamental-frequency pitch and duration contours improves L2 intonation, Mandarin
tones, and Japanese pitch-accent contrasts20.
● Self-imitation ("Golden Speaker") and voice-matched model comparison:
Comparing your recording against a reference speaker whose pitch range and speaking
rate closely match your own—or against prosodically adapted self-imitation—accelerates
prosodic convergence and speech-rate improvement while lowering psychological and
identity resistance141.
● Structured shadowing with self-recording (and face/video cues where available): A
2025 systematic review of 44 shadowing studies reported positive fluency gains in 8 of 8
studies and generally positive prosody gains across 11 studies (intonation, rhythm, weak
forms, pitch); mobile shadowing with self-recording (Foote & McDonough, 2017)
significantly boosted comprehensibility and fluency, and an fMRI study of 42 Japanese
learners found visible facial cues improved shadowing accuracy144.
● High-Variability Phonetic Training (HVPT) and minimal pairs as a perceptual
foundation: Listening to target contrasts across multiple talkers and contexts with
immediate feedback delivers large perceptual gains (g = 0.92–1.02 across 99 studies in
Studies in Second Language Acquisition)146. Because perception-only production gains
are moderate (g = 0.49; Sakai & Moorman, 2018: d = 0.52), decay over ~1.4 months (g =
0.26), and fail to generalize well to new words, minimal pairs should lead directly into
active production148.
● Speech motor-learning progression (blocked → variable/random practice with
fading feedback): Maas et al. (2008) demonstrate that while blocked, high-feedback
drills aid initial acquisition, durable retention and real-world transfer require
progressing to varied sentences, randomized scheduling, and reduced feedback
frequency so learners build internal self-monitoring139.
What the Research Does NOT Support (or Flags as Weak/Counterproductive):
● Opaque overall percentage or single Goodness-of-Pronunciation (GOP) scores
alone: Giving a learner a macro score like "78%" without pinpointing the specific sound or
corrective action leaves them guessing how to improve and erodes trust11.
● Raw spectrograms or loudness waveforms without interpretive scaffolding: Classic
CAPT research (Chun, 1998; Neri et al., 2002; Hirata, 2004) cautions that raw acoustic
displays are uninterpretable to non-phoneticians (e.g., F0 breaks do not align neatly with
word boundaries) and add cognitive load unless simplified or accompanied by explicit
self-analysis training (Olson, 2014)20.
● Binary pass/fail dictation-only ASR (e.g., legacy Duolingo/Babbel drills): Commercial

dictation engines tuned for native speakers either reject comprehensible L2 speech or
silently autocorrect mispronunciations via language models, offering poor diagnostic
guidance11.
● Massed cramming and endless isolated-word read-aloud drills: Massed training
produces roughly half the retention effect of spaced practice157, and isolating words
without returning them to connected speech limits transfer to spontaneous
conversation131.
● Shadowing alone to repair specific vowel/consonant confusions: The 2025
shadowing review found evidence for segmental accuracy inconclusive (only 4 studies,
mixed quality)145—shadowing builds fluency and prosody, whereas segmental contrasts
need perception + explicit articulatory drills.
● Orthography-first exposure without audio anchoring: Bassetti’s (2024) review shows
even brief initial exposure to written spellings triggers persistent L1 orthographic
interference that resists subsequent correction159—supporting audio-first playback
before revealing spelling.

Session Length, Frequency, and What Keeps Learners Practicing
Empirical cadence guidelines converge tightly across studies. Optimal sessions run 10–15
minutes (rarely needing to exceed 20 minutes): Li & DeKeyser’s (2025, Studies in Second
Language Acquisition) phonetic spacing study delivered ~10-minute sessions with a 15-minute
ceiling, while Foote & McDonough’s (2017) mobile shadowing study used 10+ minute sessions
at least four times weekly144. Distributed practice across the week substantially outperforms
cramming: Li & DeKeyser (2025) found spaced phonetic practice (whether equal or expanding
intervals) yielded roughly double the effect size and 20%–40% higher retention than massed
practice, aligning with Kim & Webb’s (2022) meta-analysis of 48 spacing experiments157.
Crucially, programs must sustain engagement past the first month: Ngo et al. (2024) found ASR
training of 4 weeks or less was rarely effective, whereas 5–8 weeks and 9+ weeks
generated substantial gains11.
Because self-directed online language learning exhibits dropout rates orbiting 90%162,
retention mechanics must bridge short-term habits into durable intrinsic motivation.
Longitudinal AI-feedback research (Huang & Pan, 2026) demonstrates a mediated
psychological chain: Perceived Diagnosticity → Trust in AI Feedback → Pronunciation
Self-Efficacy → Pronunciation Performance11. Whenever scoring feels arbitrary or opaque,
trust collapses and practice stops; conversely, private ASR practice consistently reduces
Foreign Language Speaking Anxiety (FLSA) and encourages linguistic risk-taking without
social embarrassment11. Under Self-Determination Theory, light gamification (streaks, small
milestones) helps scaffold the first 30–90 days while habits consolidate—health-habit
research places median automaticity at 59–66 days, and Duolingo’s internal analyses report
learners who reach a 7-day streak are 2.4x more likely to return the next day and 3.6x more
likely to finish a course161—only if tied to meaningful retrieval rather than XP grinding or
punishing energy caps34. Long-term persistence rests on autonomy (drilling phrases you
chose), competence (hearing real improvement within an achievable ~90% retrieval success

target), and optional relatedness (Ngo et al., 2024 found peer-supported ASR delivers larger
gains than solo use, pointing toward optional single-clip sharing with a human tutor or friend
rather than intrusive leaderboards)23.

Summary for Ichido
Top 5 Features to Build
1. On-Device Dual-Layer Feedback Engine (Explicit Phoneme + Simplified Pitch
Contour): Do not rely solely on Apple’s SpeechTranscriber, which outputs text without
phonetic precision18. Combine iOS 26/27’s on-device SpeechAnalyzer / VAD framework
with quantized CoreML acoustic alignment running on the Apple Neural Engine for
sound-level intelligibility feedback alongside local F0 pitch-and-stress contour
overlays4. Surface only the 1–2 highest-intelligibility-impact targets per take—never a
wall of red markings—paired with a concise mouth/tongue cue, near-instant local
turnaround with zero server freezes, full offline operation, and an explicit "Audio never
leaves your iPhone" architecture4.
2. Custom Phrase Studio with Micro-Loop Shadowing and Instant A/B Replay: Let users
type, paste, or speak any real-world phrase (presentation openers, interview answers,
daily conversations) or pick from adult-oriented starter packs, generating clear reference
audio in selectable accents (US, UK, Australian, Canadian, and regional varieties as
languages expand)6. Prioritize three controls competitors consistently neglect:
adjustable speed (0.7x–1.0x) without pitch distortion, tap-a-word or 2–3 word
micro-looping, and one-tap A/B back-to-back playback (model immediately followed
by your recording) with full AirPods/Bluetooth mic reliability10.
3. Perception-First Minimal-Pair Micro-Checks & Voice-Matched References: When
local analysis detects a recurring segmental error (such as /ɪ/ vs. /iː/ in live/leave, or later
Mandarin tones and Japanese pitch accents), offer an optional 30-second
High-Variability minimal-pair ear check across multiple voices before returning to
production—paired with a voice-matched ("Golden Speaker") reference selector
matching the learner’s natural pitch range28. Include an Audio-First / No-Reading toggle
(hiding spelling until after listening) to prevent orthographic interference and support
dyslexic or hands-free learners26.
4. Local Error-Memory Queue with Spaced Variable Transfer: Route struggled
phonemes and phrases into a private, on-device spaced-repetition queue calibrated to
10–15 minutes per day, 4–5 days a week157. Grounded in speech motor-learning
science, automatically graduate fixed sounds from blocked word isolation → your
original phrase → fresh contextual sentences, while fading visual prompts on
mastered sounds so learners develop durable real-world self-monitoring131.
5. Private Voice Time-Capsule & Optional One-Tap Tutor Export: Replace noisy XP
leagues and guilt-tripping mascots with a private Before / After Audio Timeline (playing
Day 1 beside Day 14 and Day 45 on the same phrase across a realistic 5–8 week horizon)
so competence is unmistakably audible11. Add an explicit Export Single Clip button (local
audio + aligned text) so learners who want occasional human input from an italki coach or

friend can capture peer-assisted CAPT gains strictly on their own terms23.

Top 3 Mistakes Competitors Make
1. Predatory Trial Traps and Paywalling Before Value: Locking core functionality after 1–2
lessons and auto-charging 100–170 annual plans after opaque 7-day trials is the #1 driver
of 1-star App Store reviews and public backlash (ELSA, BoldVoice, Praktika, Duolingo)7.
Ichido’s counter-move: Ship a genuinely usable no-card-required free tier (e.g., daily
custom-phrase analyses plus unlimited local record-and-compare playback), price
transparently with a flexible monthly option (for example, 9. 99–12.99/month, aligned with
reviewer elasticity74) alongside an annual plan (69–89/year) or optional lifetime unlock
managed strictly via Apple subscriptions, and send a proactive 48-hour trial-end
reminder.
2. Destroying Diagnostic Trust Through Either Lenient Theater or "% Native" Shaming:
Duolingo and Speak rubber-stamp mistakes to protect streaks; Babbel rejects native
speakers on monosyllables; ELSA and BoldVoice market opaque "% native" scores that
fuel insecurity and false-negative frustration7. Ichido’s counter-move: Frame feedback
strictly around Clarity & Intelligibility, display honest uncertainty states when
background noise degrades audio (rather than issuing a fake failure), and keep
side-by-side self-playback central so learners verify every cue with their own ears.
3. Cloud Latency, Fragile Audio Routing, and Voice-Data Harvesting: Uploading every
short recording to cloud servers causes 5–10 second stalls (ELSA), mid-lesson
disconnects (Praktika), dead offline commutes, and privacy policies that reuse biometric
voice samples to train ML models (BoldVoice)5. Ichido’s counter-move: Turn 100%
on-device Apple Silicon processing into both a speed-and-reliability advantage
(instant response on subways and flights, seamless AirPods support) and an
unmistakable privacy moat.

What a Great First 2 Minutes in Ichido Should Feel Like
The first 120 seconds must respect an adult learner’s time, eliminate every sign-up and
credit-card wall, keep all audio strictly inside the iPhone’s local on-device boundary, and deliver
a concrete, audible "I just heard myself sound clearer" breakthrough before asking for any
commitment4.
1. 0:00–0:20 — Zero-Friction Arrival & Ownership: No account creation, no multi-screen
survey, and no paywall47. The app opens to a calm, minimalist iOS canvas with a subtle
top badge ("Private · Processed on your iPhone") and one inviting prompt: "What’s one
phrase you want to say clearly today?" Users type or paste a real sentence (e.g., "I'd like to
walk you through our quarterly roadmap") or tap one of three practical starter phrases
(Work, Everyday, Tricky Sounds) and optionally choose their target accent (US, UK,
Canadian, Australian)6.
2. 0:20–0:45 — Listen First, Tune the Ear: Ichido immediately plays a natural,
voice-matched reference—before overwhelming the screen with phonetic
symbols—tracing a clean stress-and-pitch ribbon across the phrase as it plays20. A
single speed toggle (0.8x / 1.0x) sits underneath so learners can hear word linking and

vowel reductions cleanly90.
3. 0:45–1:15 — Effortless On-Device Recording: One tap (never push-and-hold) begins
local capture using smart voice-activity detection (VAD) that stops cleanly when the
learner finishes speaking—working reliably over both built-in mic and AirPods with zero
countdown anxiety10. Local Neural Engine analysis completes almost instantaneously with
no cloud spinner4.
4. 1:15–1:45 — One High-Impact Fix + Instant A/B Compare: Instead of flashing "74%
Native" and a sea of red flags, Ichido highlights one highest-impact clarity target (such
as the stressed vowel in walk or sentence-final pitch contour), offers a plain-English
articulatory cue (e.g., "Drop your jaw slightly lower and hold the vowel"), and presents a
one-tap Compare button that plays the reference word followed back-to-back by the
user’s own clip10. The learner taps the highlighted word to loop that two-word chunk,
records Take 2, and watches and hears the sound snap into clear alignment.
5. 1:45–2:00 — Audible Proof & Calm Habit Invitation: Ichido surfaces a one-tap Take 1
vs. Take 2 playback comparison—delivering undeniable, immediate proof that practice
works10. Only after this win does Ichido quietly ask: "Save this phrase to a 10-minute daily
habit?"—offering optional local reminders with zero pressure to enter a credit card until
the learner has experienced sustained diagnostic trust across multiple sessions11.

Works cited
1. Language Learning Revenue and Usage Statistics (2026),

https://www.businessofapps.com/data/language-learning-app-market/

2. Which AI education startup is growing the fastest? - New Market Pitch,

https://newmarketpitch.com/blogs/news/ai-education-growing-startup

3. 85 Hottest AI Startups to Watch in 2026 [By Valuation, Funding,

https://wellows.com/blog/ai-startups/

4. Arnav Chauhan | PDF | Feedback | Application Software - Scribd,

https://www.scribd.com/document/1055206391/Arnav-Chauhan
5. ELSA Speak - English Learning - Ratings & Reviews - App Store,
https://apps.apple.com/ua/app/1083804886?see-all=reviews&platform=iphone
6. Speak vs ELSA Speak: Which Is Better for Real English?,
https://www.speakduo.com/blog/speak-vs-elsa-speak-which-is-better-for-real-e
nglish
7. https://play.google.com/store/apps/details?id=com.wellocution.androidapp&hl=en
_CA
8. ELSA Speak: English Learning - Apps on Google Play,
https://play.google.com/store/apps/details/ELSA_Speak_Online_English_Learning_
Practice_App?id=us.nobarriers.elsa&hl=en
9. https://play.google.com/store/apps/details/Babbel:+Aprender+idiomas?id=com.ba
bbel.mobile.android.en&hl=en_CA
10.https://apps.apple.com/us/app/id1567841142?see-all=reviews
11. (PDF) Automatic speech recognition and pronunciation learning,
https://www.researchgate.net/publication/394372562_Automatic_speech_recogni

tion_and_pronunciation_learning
12.Mobile Operating System Market Share Worldwide,
https://gs.statcounter.com/os-market-share/mobile/worldwide
13.https://www.mobiloud.com/blog/android-vs-ios-market-share/
14.iOS vs Android Share by Country, 2026 - Appy,
https://appy.to/blog/iphone-android-huawei-share-by-country
15.https://into-group.net/most-studied-languages/
16.Global language learning statistics and trends - Preply,
https://preply.com/en/blog/global-language-learning-report/
17.unknown_url
18.Apple SpeechAnalyzer vs Whisper (2026): What It Missed - LoroNote,
https://loronote.com/en/blog/apple-speechanalyzer-vs-whisper
19.FluidAudio - Swift Package Index,
https://swiftpackageindex.com/FluidInference/FluidAudio
20.(PDF) Computer Assisted Pronunciation Training for Native English,
https://www.researchgate.net/publication/248906581_Computer_Assisted_Pronu
nciation_Training_for_Native_English_Speakers_Learning_Japanese_Pitch_and_Du
rational_Contrasts
21.SpeechAnalyzer | Apple Developer Documentation,
https://developer.apple.com/documentation/speech/speechanalyzer
22.Apple SpeechAnalyzer Review (2026): Honest Verdict on the On,
https://kompozy.io/reviews/apple-speechanalyzer
23.(PDF) The effectiveness of automatic speech recognition in ESL/EFL,
https://www.researchgate.net/publication/370012855_The_effectiveness_of_auto
matic_speech_recognition_in_ESLEFL_pronunciation_A_meta-analysis
24.Technology-Mediated Corrective Feedback (Chapter 11),
https://www.cambridge.org/core/books/cambridge-handbook-of-corrective-fee
dback-in-second-language-learning-and-teaching/technologymediated-correcti
ve-feedback/3B978A4925821A5A7BFB1526A8ACACE3
25.https://apps.apple.com/us/app/speak-language-learning/id1286609883?see-all=r
eviews&platform=ipad
26.Speak App Review (And A Cheaper Alternative) - YouTube,
https://www.youtube.com/watch?v=NKEHMFyzTd8
27.https://apps.apple.com/gb/app/1624701477?see-all=reviews&platform=iphone
28.Why most accent training advice on YouTube is actually making you,
https://www.reddit.com/r/languagelearning/comments/1r80tf4/why_most_accent
_training_advice_on_youtube_is/
29.Honest 2026 Review of Its Pronunciation Coach and IELTS Mode,
https://ieltsbiz.com/blog/elsa-speak-ielts-review
30.ELSA Reviews | Read Customer Service Reviews of elsaspeak.com,
https://ca.trustpilot.com/review/elsaspeak.com
31.ELSA Speak – English Learning - App Store - Apple,
https://apps.apple.com/us/app/elsa-speak-english-learning/id1083804886
32.Best Language Apps With Real-Time Pronunciation Feedback (2026),
https://lingrow.io/blog/best-language-apps-with-real-time-pronunciation-feedba

ck
33.ELSA Speak - English Learning - Ratings & Reviews - App Store,
https://apps.apple.com/ph/app/1083804886?see-all=reviews&platform=iphone
34.ELSA Speak for ESL Teachers: 2026 Review - Tahric Teaches,
https://tahricteaches.com/elsa-speak-esl-teachers-review/
35.BoldVoice VS ELSA Speak? : r/EnglishLearning - Reddit,
https://www.reddit.com/r/EnglishLearning/comments/1idkmpt/boldvoice_vs_elsa_
speak/
36.Preparing for IELTS with 8-10 months left. Is ELSA Speak worth it, or,
https://www.reddit.com/r/IELTS/comments/1xjm601/preparing_for_ielts_with_810_
months_left_is_elsa/
37.Speak: Language Learning – Applications sur Google Play,
https://play.google.com/store/apps/details?id=com.selabs.speak&hl=ln
38.https://play.google.com/store/apps/details?id=com.selabs.speak
39.I Tested 5 AI Language Learning Apps for 30 Days. Here is My,
https://www.reddit.com/r/AI_language_learners/comments/1ua30gx/i_tested_5_ai
_language_learning_apps_for_30_days/
40.Speak: Language Learning - App Store - Apple,
https://apps.apple.com/at/app/speak-language-learning/id1286609883?l=en-GB&
platform=ipad
41.Speak vs Duolingo (2026): Which Gets You Speaking? - Langua,
https://languatalk.com/blog/speak-vs-duolingo/
42.Praktika: Английский язык - Оценки и отзывы - App Store - Apple,
https://apps.apple.com/us/app/1624701477?l=ru&see-all=reviews&platform=ipad
43.Praktika AI Reviews | 2 of 78 - Trustpilot,
https://ca.trustpilot.com/review/praktika.ai?page=2
44.https://play.google.com/store/apps/details/Praktika_AI_Language_Tutor?id=ai.prak
tika.android&hl=en_ZA
45.33 Best Speaking Practice and AI Conversation Apps (2026) | Slova,
https://getslova.com/blog/best-apps-for-speaking-practice/
46.Praktika – AI Language Tutor - App Store - Apple,
https://apps.apple.com/pl/app/praktika-ai-language-tutor/id1624701477
47.Praktika – AI Language Tutor - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/sg/app/1624701477?see-all=reviews&platform=iphone
48.https://www.researchgate.net/publication/400632301_Enhancing_pronunciation_t
raining_with_artificial_intelligence_Evaluating_the_BoldVoice_application
49.BoldVoice: Accent Training - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/my/app/1567841142?see-all=reviews&platform=iphone
50.Duolingo: Learn Languages - App Store - Apple,
https://apps.apple.com/us/app/duolingo-learn-languages/id570060128
51.Duolingo: Languages & Chess – Apps on Google Play,
https://play.google.com/store/apps/details?id=com.duolingo&hl=en-GB
52.Babbel vs Duolingo: Which Wins for Speaking? - Practice Me,
https://practiceme.app/vs/babbel-vs-duolingo
53.Duolingo: Language & Chess - Ratings & Reviews - App Store - Apple,

https://apps.apple.com/eg/app/570060128?see-all=reviews&platform=iphone
54.Video calling Lilly is very frustrating. Max's features aren't worth it.,
https://www.reddit.com/r/duolingo/comments/1qjh61s/video_calling_lilly_is_very_fr
ustrating_maxs/
55.Duolingo Max Review: Is Video Call Worth It? - Practice Me,
https://practiceme.app/vs/duolingo-max
56.ISSEN vs Duolingo: Best App for Speaking (2026),
https://www.issen.com/blog/best-app-speaking-issen-duolingo/
57.Duolingo: Language & Chess - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/fj/app/570060128?see-all=reviews&platform=ipad
58.Duolingo: Learn Languages - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/us/app/570060128?see-all=reviews&platform=mac
59.The Spanish video calls with Lily doesn't show corrections for my,
https://www.reddit.com/r/duolingo/comments/1qjubh8/the_spanish_video_calls_w
ith_lily_doesnt_show/
60.Speak vs Duolingo for English Speaking: 2026 Comparison,
https://speakshark.com/blog/speak-vs-duolingo
61.Speaking exercises stopped working. Zero response from DuoLingo,
https://www.reddit.com/r/duolingo/comments/1rvl1w0/speaking_exercises_stopp
ed_working_zero_response/
62.The speech recognition exercises are completely dysfunctional.,
https://www.reddit.com/r/duolingo/comments/1vh0pms/the_speech_recognition_
exercises_are_completely/
63.I am happy Duolingo made the Video calls standard with super,
https://www.reddit.com/r/duolingo/comments/1xypap3/i_am_happy_duolingo_ma
de_the_video_calls_standard/
64.I'm losing my mind, is there something wrong with the “beau” card?,
https://www.reddit.com/r/duolingo/comments/1stirel/im_losing_my_mind_is_there
_something_wrong_with/
65.The Best AI Tools for Online Learning in 2026 - TimTis,
https://www.timtis.com/blog/the-best-ai-tools-for-online-learning-in-2026/
66.Is Babbel Worth It in 2026? An Honest Babbel Review - Slova,
https://getslova.com/blog/is-babbel-worth-it/
67.Read Customer Service Reviews of babbel.com - Trustpilot,
https://ca.trustpilot.com/review/babbel.com
68.Babbel vs Duolingo - Jacob Laguerre,
https://jacoblaguerre.com/language-learning/babbel-vs-duolingo/
69.Babbel.com - Prices, https://my.babbel.com/en/prices
70.Babbel Review: What You Should Know Before Subscribing (2026),
https://heklin.com/babbel-review-what-you-should-know-before-subscribing
71.Babbel Review After Two Weeks: 7/10 - Yak Yacker,
https://yakyacker.com/reviews/babbel/
72.Babbel Speech recognition not working - e/OS community,
https://community.e.foundation/t/babbel-speech-recognition-not-working/8086
0

73.How can Babbel voice detection be so bad since so long? - Reddit,

https://www.reddit.com/r/babbel/comments/1iw8jsi/how_can_babbel_voice_detec
tion_be_so_bad_since_so/
74.Busuu: Language Learning App - Ratings & Reviews,
https://apps.apple.com/us/app/379968583?see-all=reviews&platform=iphone
75.https://play.google.com/store/apps/details?id=com.busuu.android.enc
76.Busuu: Language Learning - Ratings & Reviews - App Store - Apple,
https://apps.apple.com/sa/app/379968583?see-all=reviews&platform=iphone
77.Speaking practice lesson feedback is AI slop : r/Busuu - Reddit,
https://www.reddit.com/r/Busuu/comments/1nrzxsx/speaking_practice_lesson_fee
dback_is_ai_slop/
78.ELSA Speak - English Learning - Ratings & Reviews - App Store,
https://apps.apple.com/nz/app/1083804886?see-all=reviews&platform=iphone
79.Read Customer Service Reviews of duolingo.com | 6 of 184 - Trustpilot,
https://www.trustpilot.com/review/duolingo.com?page=6
80.ELSA Speak - English Learning - Ratings & Reviews - App Store,
https://apps.apple.com/ca/app/1083804886?see-all=reviews&platform=iphone
81.BoldVoice: Устранение акцента - Оценки и отзывы - App Store,
https://apps.apple.com/us/app/1567841142?l=ru&see-all=reviews&platform=iphon
e
82.BoldVoice: 发音训练 - 评分及评论 - App Store - Apple,
https://apps.apple.com/us/app/1567841142?l=zh-Hans-CN&see-all=reviews&platf
orm=mac
83.BoldVoice: Pronuncia inglese - Valutazioni e recensioni - App Store,
https://apps.apple.com/it/app/1567841142?see-all=reviews&platform=iphone
84.Cheapest Language Learning Apps Worth Paying For ... - Taalhammer,
https://www.taalhammer.com/the-most-affordable-language-learning-apps-that
-are-actually-worth-it-taalhammer-vs-duolingo-and-5-more/
85.Testing the Top 6 AI English Learning Apps with Free Features,
https://www.youtube.com/watch?v=dgLzHz3gTAI
86.The Best and Worst Language Learning Apps in 2027 - YouTube,
https://www.youtube.com/watch?v=_w7sK2GYw54
87.Looking for the best apps/resources to improve English speaking,
https://www.reddit.com/r/EnglishLearning/comments/1ui8tpb/looking_for_the_bes
t_appsresources_to_improve/
88.Hello people, are anyone "shadowing" while language learning,
https://www.reddit.com/r/languagelearning/comments/1vvcz42/hello_people_are
_anyone_shadowing_while_language/
89.Praktika：AI语言学习与口语陪练 - 评分及评论 - App Store,
https://apps.apple.com/us/app/1624701477?l=zh-Hans-CN&see-all=reviews&platf
orm=ipad
90.‎Babbel: Learning Languages - 評分與評論 - App Store,
https://apps.apple.com/us/app/829587759?l=zh-Hant-TW&see-all=reviews&platfo
rm=iphone
91.Praktika – AI Language Tutor - App Store - Apple,

https://apps.apple.com/qa/app/praktika-ai-language-tutor/id1624701477
92.ELSA Speak Reviews, Pros and Cons - 2026 Software Advice,
https://www.softwareadvice.com/lms/elsa-speak-profile/reviews/
93.Fluent American Accent App: LIVE PREVIEW - YouTube,
https://youtube.com/live/4n5576PtEmM
94.Privacy Policy | BoldVoice | American Accent Training App,
https://boldvoice.com/privacy
95.Cloud English - YouTube, https://www.youtube.com/@CloudEnglish/videos
96.Is Duolingo Still Worth It in 2026? - YouTube,
https://www.youtube.com/watch?v=7o1_QGPT2G4
97.Which is the best pronunciation app for English in 2025? - YouTube,
https://www.youtube.com/watch?v=FK3IWD2mjB0
98.Unbiased and detailed Praktika review by a qualified ... - YouTube,
https://www.youtube.com/watch?v=_MJJrzLbavc
99.I Tried 67 AI Language Learning Apps - Here's The Top 9 - YouTube,
https://www.youtube.com/watch?v=l9u7LRNOAYM
100. Takeaways - Loïs Talagrand, https://loistalagrand.com/blog/takeaways-1
101. Interview with Dr. Tracey Derwing - Loïs Talagrand,
https://loistalagrand.com/blog/takeaways-1/interview-with-dr-tracey-derwing-9
102. The World's Best AI Pronunciation Tool - YouTube,
https://www.youtube.com/watch?v=VT7JTWv0B68
103. The Perfect Shadowing Tool? - YouTube,
https://www.youtube.com/watch?v=w7RWvwWULq4
104. Duolingo Isn't 'Free' Anymore — Lily Told Me Why - YouTube,
https://www.youtube.com/watch?v=y8cd1oT3G4Q
105. Praktika AI vs ELSA Speak: Which One Is Better? - YouTube,
https://www.youtube.com/watch?v=X08B_OGhMzo
106. I tested the new Praktika AI app 2026 (Honest Review) - YouTube,
https://www.youtube.com/watch?v=XHOgBkR-yMo
107. BoldVoice App Review | Can It Improve Your English Accent Fast?,
https://www.youtube.com/watch?v=JDqiW-4pXhU
108. Has shadowing actually made anyone fluent, or is it just ... - Reddit,
https://www.reddit.com/r/languagelearning/comments/1sptmq1/has_shadowing_a
ctually_made_anyone_fluent_or_is/
109. British Accent Shadowing - Sense and Sensibility - Chapter 10,
https://www.youtube.com/watch?v=WIiIE3-aHfE
110. 15-minute shadowing practice for English pronunciation | Breaking,
https://hadarshemesh.com/magazine/shadowing-practice-with-breaking-bad/
111. Speaking English | How to Understand Native Speakers,
https://rachelsenglish.com/how-to-understand-native-speakers/
112. Ben Franklin Exercise®: Where I live (Study American English),
https://rachelsenglish.com/esl-pronunciation-exercise-live-ben-franklin-exercise/
113. how do you improve your pronunciation and get rid of your accent?,
https://www.reddit.com/r/languagelearning/comments/1sq51h8/how_do_you_imp
rove_your_pronunciation_and_get_rid/

Build The American English Base Posture To Improve Your Accent,
https://www.youtube.com/watch?v=jCQZieqgPvY
115. Let this go before 2026 if you want confident English - YouTube,
https://www.youtube.com/watch?v=6cnCGeoCFLI
116. Best Language Learning Apps 2027, Ranked by an App Founder,
https://www.youtube.com/watch?v=aSwS8IiChfA
117. Any AI app that can help me learn phonics and improve rhythm?,
https://www.reddit.com/r/EnglishLearning/comments/1i5lmsm/any_ai_app_that_ca
n_help_me_learn_phonics_and/
118. Language Learning Market Size & Share 2026-2035,
https://www.gminsights.com/industry-analysis/language-learning-market
119. Language Learning App Market to Reach $227B by 2035 - Pinlearn,
https://pinlearn.com/language-learning-app-market/
120. Most Studied Languages: How to Choose Your First One - Speakedy,
https://speakedy.com/guides/most-studied-languages-choose-your-first-langua
ge/
121. https://blog.duolingo.com/2025-duolingo-language-report/
122. Which Language Does Every Country Want to Learn? - Word Tips,
https://word.tips/multilingual-world/
123. Learning English app | Official Website - ELSA Speak,
https://vn.elsaspeak.com/en/homepage/
124. About ELSA Speak | Our Story & Mission, https://elsaspeak.com/en/about-us
125. OpenAI-backed Speak closes $78M at $1B valuation for AI-powered,
https://techfundingnews.com/openai-backed-speak-closes-78m-at-1b-valuation
-for-ai-powered-language-tutor/
126. Best Languages to Localize Your iOS App Into,
https://appstorelocalization.com/blog/best-languages-app-localization
127. BoldVoice Referral Code — 10% Off Annual Plan + Free Trial,
https://www.wealthperks.ca/boldvoice-referral-code
128. iPhone vs Android Malaysia 2026: Market Share by Platform - ZenWeb,
https://zenweb.my/blog/iphone-vs-android-malaysia/
129. iOS share of mobile page views by market - Shopify data - Deploi,
https://deploi.ca/shopify/data/charts/ios-share-of-mobile-visits-by-market
130. Best Languages to Learn in 2027 (Ranked, With Real Hours) - Nivelo,
https://getnivelo.com/guides/best-languages-to-learn-2027
131. Best AI Pronunciation Apps (2026) - MeloLingua,
https://melolingua.com/blog/ai-language-learning-pronunciation
132. using Praat to promote multimedia foreign language learning,
https://www.researchgate.net/publication/358658691_Computer-aided_feedback
_on_the_pronunciation_of_Mandarin_Chinese_tones_using_Praat_to_promote_m
ultimedia_foreign_language_learning
133. Best Chinese Learning Resources in 2026 - iTalki,
https://www.italki.com/en/blog/chinese-learning-resources
134. Everybody complains how bad Duo is... So I checked of the grass is,
https://www.reddit.com/r/duolingo/comments/1qqn4nj/everybody_complains_ho
114.

w_bad_duo_is_so_i_checked/
135. The Effectiveness of L2 Pronunciation Instruction: A Narrative Review,
https://www.researchgate.net/publication/271827649_The_Effectiveness_of_L2_Pr
onunciation_Instruction_A_Narrative_Review
136. Revisiting the Intelligibility and Nativeness Principles | Request PDF,
https://www.researchgate.net/publication/345637925_Revisiting_the_Intelligibility_
and_Nativeness_Principles
137. (PDF) Computer-assisted pronunciation training: A systematic review,
https://www.researchgate.net/publication/384149490_Computer-assisted_pronu
nciation_training_A_systematic_review
138. The Effectiveness of Second Language Pronunciation Instruction,
https://www.researchgate.net/publication/274178849_The_Effectiveness_of_Seco
nd_Language_Pronunciation_Instruction_A_Meta-Analysis
139. Optimizing voice therapy interventions: the application of the ... - PMC,
https://pmc.ncbi.nlm.nih.gov/articles/PMC13152083/
140. A systematic literature review of research on automatic speech,
https://www.tandfonline.com/doi/pdf/10.1080/2331186X.2025.2466288
141. Effects of imitation and self-imitation practice on L2 pronunciation,
https://www.researchgate.net/publication/366608478_Effects_of_imitation_and_s
elf-imitation_practice_on_L2_pronunciation_progress
142. After Self-Imitation Prosodic Training L2 Learners Converge ... - MDPI,
https://www.mdpi.com/2226-471x/9/1/33
143. (PDF) After Self-Imitation Prosodic Training L2 Learners Converge,
https://www.researchgate.net/publication/377616001_After_Self-Imitation_Prosod
ic_Training_L2_Learners_Converge_Prosodically_to_the_Native_Speakers
144. Using shadowing with mobile technology to improve L2 pronunciation,
https://www.researchgate.net/publication/316002411_Using_shadowing_with_mo
bile_technology_to_improve_L2_pronunciation
145. A Systematic Review of Research on the use of Shadowing for,
https://www.tandfonline.com/doi/full/10.1080/29984475.2025.2546827
146. High variability phonetic training (HVPT): A meta-analysis of L2,
https://www.cambridge.org/core/journals/studies-in-second-language-acquisitio
n/article/high-variability-phonetic-training-hvpt-a-metaanalysis-of-l2-perceptual
-training-studies/6ABB8C1F32D88D53EA8D05A4565E76F6
147. (PDF) Effects of Perception-Focused High Variability Phonetic Training,
https://www.researchgate.net/publication/395695951_Effects_of_Perception-Focu
sed_High_Variability_Phonetic_Training_Impacts_on_Perception_Production_and_
Phonological_Working_Memory_in_Elementary_EFL_Learners
148. Does perceptual high variability phonetic training improve L2,
https://www.cambridge.org/core/journals/applied-psycholinguistics/article/doesperceptual-high-variability-phonetic-training-improve-l2-speech-production-ametaanalysis-of-perceptionproduction-connection/E38D8F5CE65DC708137B0E
95F97C6BC7
149. (PDF) The Effects of Perception- vs. Production-based Pronunciation,
https://www.researchgate.net/publication/337639413_The_Effects_of_Perception-

_vs_Production-based_Pronunciation_Instruction
150. The Effect of Motor Learning Theory to Speech of an ESL Student,
https://jslhd.org/xml/24936/24936.pdf
151. Motor Learning Treatment Therapy - Huskie Commons,
https://huskiecommons.lib.niu.edu/cgi/viewcontent.cgi?article=1813&context=stud
entengagement-honorscapstones
152. Motor Learning Principles for Speech Disorders | PDF - Scribd,
https://www.scribd.com/document/958938860/Maas-et-al-ARTICLE-MOTOR-LEA
RNING
153. proceedings of the 9th annual pronunciation in second language,
https://apling.engl.iastate.edu/wp-content/uploads/sites/221/2018/09/PSLLT-Proce
edings-9_9-14-18_2.pdf
154. A Practical Approach to Using Speech Analysis Software in Second,
https://www.researchgate.net/publication/265902330_Phonetics_and_Technology
_in_the_Classroom_A_Practical_Approach_to_Using_Speech_Analysis_Software_i
n_Second-language_Pronunciation_Instruction
155. Different Delivery Modes of Corrective Feedback (Part III),
https://www.cambridge.org/core/books/cambridge-handbook-of-corrective-fee
dback-in-second-language-learning-and-teaching/different-delivery-modes-ofcorrective-feedback/131B69578B6BD9810AF842D6D7BED540
156. The Cambridge Handbook of Corrective Feedback in Second - Scribd,
https://www.scribd.com/document/804175965/The-Cambridge-Handbook-of-Co
rrective-Feedback-in-Second-Language-Learning-and-Teaching-Hossein-Nassaj
i-Eva-Kartchava-Z-Library
157. Optimizing L2 phonetic learning | Studies in Second Language,
https://www.cambridge.org/core/journals/studies-in-second-language-acquisitio
n/article/optimizing-l2-phonetic-learning/1DF617B31C08FE04252E293B83481493
158. Optimizing L2 phonetic learning: Spaced vs. massed training schedule,
https://www.researchgate.net/publication/398876770_Optimizing_L2_phonetic_le
arning_Spaced_vs_massed_training_schedule
159. A critical examination of research on the teaching of pronunciation in,
https://hal.science/hal-05196472/document
160. Optimizing L2 phonetic learning,
https://www.cambridge.org/core/services/aop-cambridge-core/content/view/1DF
617B31C08FE04252E293B83481493/S0272263125101447a.pdf/optimizing_l2_phon
etic_learning.pdf
161. English speaking practice at home, alone: a 15-minute daily routine,
https://heyasha.co/english-speaking-practice-at-home
162. [Page de garde] - HEC Montréal,
https://biblos.hec.ca/biblio/memoires/elnemr_remy_m2025.pdf
163. Journal of Educational Sciences,
https://jes.ejournal.unri.ac.id/index.php/JES/article/download/1785/975
164. ASR Systems for Improving English Pronunciation | PDF - Scribd,
https://www.scribd.com/document/964339776/I-Can-Speak-Improving-English-P
ronunciation-Through-Automatic-Speech-Recognition-based-Language-Learnin

g-Systems
165. Gamification in Language Apps: What Helps, What Hurts - LinGoat,
https://lingoat.app/en/blog/gamification-language-learning-apps/
166. Every Psychology Technique in Calorie Tracking Apps 2026 | Nutrola,
https://nutrola.app/en/blog/every-psychology-technique-in-calorie-tracking-app
s-complete-encyclopedia-2026
167. The Effectiveness of Gamification in Enhancing English Language,
https://journalshub.org/index.php/JUPENSI/article/download/5238/5082/18653
168. Listen to Price Power podcast | Deezer,
https://www.deezer.com/show/1002268041
169. SpeechDetector | Apple Developer Documentation,
https://developer.apple.com/documentation/speech/speechdetector


# AIO Home, the Android launcher with the tiger: design

Status: all questions for the first version answered on 2026-12-24, the critic's changes accepted. The trial app (step 0) is in `trial/` and is being tried on the phone since 2026-12-24; nothing else is built.

## Goal
Chris, 2026-12-24: "For phone I was thinking an android launcher fully developed for agentic interaction."

## Decisions
Numbered as Chris makes them.

- D1 (2026-12-24): the tiger is drawn as "Lean, 6 layers" (6 fur and 3 knit layers, 0.7 of the width and height, no shadow, no edge smoothing). Chris: "Lean, 6 layers looks fine".
- D2 (2026-12-24): after unlocking, Chris sees "only tiger and a mic button". No cards, app icons or conversation on the home screen itself.
  - Changed by Chris on 2026-12-27: "Move the tiger and the conversation button up and allow two rows of apps in a similar way the stock android launcher allows." Under the mic button are two rows of four apps or folders.
  - Changed by Chris on 2026-12-27: "Add one more row of apps on the homescreen, add more spacing between the conversation button and the apps on the homescreen". Three rows of four, and the tiger is drawn a sixth smaller to make room.
- D3 (2026-12-24): "swipe down anywhere on the screen a search, swipe up from the bottom for the app list".
  - Claude's reading, open to change: a swipe from the very top edge still opens Android's notifications. The very bottom edge belongs to Android's own home gesture, which an app cannot take over, so the swipe up starts just above it; to be tested on the phone.
  - Claude's reading, open to change: one quick swipe down over the tiger opens search, stroking back and forth stays stroking.
- D4 (2026-12-24): answers come "in a bubble when sound is off, when sound is on have it speak out lout". So with sound on there is no bubble for an ordinary answer.
  - What "sound on" is (2026-12-24): Chris chose "1 + 3 + 4" of: the way Chris asked, the media volume, the ringer. Claude's reading, open to change: all three have to allow it. The tiger speaks aloud when Chris asked by voice, the media volume is above zero and the ringer is on; in every other case the answer is in the bubble. It speaks at the media volume.
  - The options contradicted each other for headphones on a silent phone (1: aloud, 4: bubble). Claude takes the quiet one: the bubble.
- D5 (2026-12-24): things that have to be seen or tapped (choices, drafts to approve, photos, long texts) appear "in the AIO app eventually". The launcher itself gets no sheet or conversation screen.
  - Open: what happens with those until AIO can show them.
- D6 (2026-12-24): "The launcher is separate as an app but must be seen as part of AIO".
  - Claude's reading, open to change: there is one agent, AIO's, and the tiger speaks for it. The launcher follows AIO's look (its colours, font and components) and its rules, such as confirming every change.
  - Consequence: AIO's spec needs an addition for voice and for acting on the phone. Nothing in the AIO repository is changed until Chris says so.
- D7 (2026-12-24): until AIO's agent exists: "Just the tiger, actions come later". No spoken commands and no temporary agent in the first version.
  - Claude's reading, open to change: search and the app list (D3) are in the first version, because without them the phone cannot open apps.
- D8 (2026-12-24): the mic button is in the first version: "Add a tiny model that lets the tiger respond, not agentic yet". The tiger can chat, but does nothing on the phone or with Chris's data.
  - Consequence: speech recognition, and speech for the answers (D4), come into the first version too.
- D9 (2026-12-24): the tiny model is Qwen3.5 0.8B, on the phone (offline, nothing leaves it). To be tried on the Pixel 9, in Chris's languages, before it is final.
  - To take care of: its card warns that thinking without a limit can loop on short prompts, so thinking is switched off or limited. The card's Pixel 9 row, on the graphics chip: 431.8 tokens/s reading, 32.8 tokens/s writing. The tiger is drawn by the same chip, so both together have to be measured.
- D10 (2026-12-24): Chris speaks Dutch and English with the tiger, and it answers in the language spoken. Recognition with Parakeet v3 and the desktop's voice Supertonic 3, both still to be tried on the Pixel 9.
  - Chris on 2026-12-27: "add the new avatar voice", the made-up boy of avatar 0.4.0, in place of Supertonic 3. It is made with Chatterbox on ONNX Runtime, which became a dependency with it. Chris chose it knowing that the tiger answers later: a sentence of 3 seconds took 4 to 5 seconds to make on an M1 Mac, and the Pixel 9 is not measured yet. The next sentence is made while the tiger says the one before.
  - To take care of: starting the model takes 5.4 s and about 0.8 GB of memory on a Pixel 9 (the card's `Qwen3.5-0.8B_mixed48_h1024.litertlm` row, needs LiteRT-LM 0.20 or later). The plan: start it when Chris taps the mic button, so it loads while Chris speaks, and close it after a quiet while.
- D11 (2026-12-24): one tap on the mic button starts a conversation: after each answer the tiger listens again, until Chris taps or stays silent.
  - Chris on 2026-12-27: "The conversation button is not responsive enough, its hard to cancel once activated. Also the state is not clear". During a conversation the button is a wide bar with a cross that says One moment, Listening, Thinking or Speaking. A tap changes it at once, without waiting for the voice, and it says Thinking as soon as Chris stops speaking.
  - Claude's reading, open to change: the conversation also ends when the screen goes off or another app opens, and the microphone is only open while the tiger visibly listens.
  - Chris on 2026-12-24: "Let Chris talk through it". The tiger keeps listening while it speaks, and speech of Chris stops it; a tap does too. It has to filter out its own voice: Android's echo cancelling is tried first, on the Pixel 9's own speaker. If that is not good enough, back to Chris with the tap as the fallback.
  - To settle by trying: how long a silence ends the conversation (Claude starts with 8 seconds).
- D12 (2026-12-24): search finds apps and the phone's contacts ("1 + 3"). Enter opens the first match; if nothing matches, Enter sends the text to the tiger, which answers in its bubble.
  - Confirmed by Chris on 2026-12-24: choosing a contact opens it in the phone's own contacts app, where Chris calls or writes; the launcher itself calls nobody. It asks for the contacts permission at the first search and works without it. The tiny model never sees the contacts.
  - Claude's reading, open to change: apps come before contacts.
  - Contacts may later come from AIO instead.
- D13 (2026-12-24): the tiger falls asleep after 20 seconds without touch and wakes at a touch or for a conversation. Awake it does what it does on the desktop: breathe, blink, look at the finger, answer taps and stroking.
  - Claude's reading, open to change: it stays awake during a conversation, and drawing stops when the screen is off or another app is in front.
  - Not in the first version: moving to music and watching videos.
- D14 (2026-12-24): behind the tiger is AIO's plain background colour, light or dark with Android, and a soft shadow under the tiger.
  - Take care: D1's lean tiger has no real shadow, so this one is a simple dark spot drawn on the ground.
- D15 (2026-12-24): the launcher gets its own repository, with the tiger's files taken over from the avatar repository at a fixed version.
- D16 (2026-12-24): it is called "AIO Home", repository and folder `aio-home`. AIO's own start page is also called Home (`app-home` in its spec): texts say "AIO Home" for the launcher and "AIO's start page" for the other.
- D17 (2026-12-24): the repository is public. Published on 2026-12-27, when Chris asked for it, with a rolling release for Obtainium; nothing in it names Chris's server, addresses or data.
- D18 (2026-12-24): messages from the desktop's `avatar` command reach the phone later, through AIO's connection.
- D19 (2026-12-24): "The mix from the start". AIO Home is a Kotlin app; Godot draws the tiger, and AIO's Flutter components draw search and the app list.
  - Consequences: AIO's components become a shared package in the AIO repository (its session is told before anything changes there), and Godot and Flutter together in one app are tried on the Pixel 9 before anything else.
  - Claude's reading, open to change: the mic button and the bubble are drawn in Kotlin over the tiger, so the home screen itself does not wait for Flutter.
  - LiteRT-LM is "Stable" for Kotlin, so the language model runs on the Kotlin side.
  - Checked on 2026-12-24: yes. A Kotlin app can hold a `GodotFragment` (Godot docs, "embedding_in_android_projects") and a `FlutterFragment` or Flutter screen (Flutter docs, "add-to-app"; start the engine ahead or the first screen is blank for a moment). Both in one app: no example found, untested. The components of AIO are part of `aio_client` and would have to become a package of their own. The other way round, Godot as a platform view in Flutter, can lower Flutter's frame rate (Flutter docs, "platform-views").
- D20 (2026-12-24): the models for hearing, answering and speaking are inside the app. Sizes on 2026-12-24: Qwen 487 MB, Parakeet v3 (int8, for sherpa-onnx) 672 MB, Supertonic 3 up to 415 MB: about 1.5 GB together.
  - Consequences: the first version asks for no internet permission at all, and every update downloads about 1.5 GB again. The models are not in git; the build fetches them at a fixed version and checks their checksums.
  - Checked by the critic on 2026-12-24: LiteRT-LM only takes a file path, so Qwen is copied out of the app once per version (487 MB extra); sherpa-onnx reads the speech models from the app. A GitHub release file must stay under 2 GiB, which about 1.6 GB does.
  - With the voice of 2026-12-27 (671 MB instead of 145) the app is about 2.05 GB, and GitHub takes at most 2.147. ONNX Runtime only takes file paths for these models, so they are copied out of the app once too, next to Qwen.
- D21 (2026-12-24): the tiger remembers only the current conversation and stores nothing. Memory comes with AIO.
- D22 (2026-12-24): the app list is one alphabetical grid of icons with names, as in AIO's own drawer. A long press opens Android's app info, where an app can be removed.
  - Added by Chris on 2026-12-27: bigger places and folders in the grid, and movement for the app list and the swipe from the bottom.
  - Claude's reading, open to change: folders are possible in the rows and in the app list, where they come first; an app in a folder of the list is not also between the others. An app is in the rows once. A held app moves home through a bar at the bottom of the list, because letting go over another app makes a folder there.
- D23 (2026-12-27): "The full UI needs to be polished primarily when it comes to the interactions". Claude's reading: everything that opens follows the finger and can be stopped halfway, what is let go glides to its place, and Flutter draws everything over the tiger, the mic button and the bubble too (which changes the reading under D19).
- D24 (2026-12-28): "I want to be able to sort the app drawer manually. This also allows to get rid of a row on the home screen. Don't display apps from the homescreen in the drawer." Changes D22 and the third row of 2026-12-27.
  - Claude's reading, open to change: the list stays from A to Z, after the folders in the order they were made, until Chris moves something in it; from then on every app keeps its place, and an app that is new or comes back from the home screen goes to the end, where such apps are from A to Z. A folder that is taken off the home screen goes to the list as a folder. The row that went leaves room, so the tiger is drawn a fifth larger and lower, as it was with two rows before. What was in the third row fills free places in the first two, and the rest goes to the list.
- D25 (2026-12-28): "When pulling down on the homescreen display two rows, one with suggested apps and one with suggested contacts." They are under the search field until something is typed.
  - Claude's reading, open to change: what is opened most and most lately from AIO Home comes first; a habit fades by half in 14 days. The counts stay on the phone. Apps that are in sight on the home screen are not suggested. Android no longer tells apps who is contacted most, so contacts are filled up with favourites, then with who was changed last; apps from A to Z.
- D26 (2026-12-28): "The app icons are too busy": the shape that apps bring for Android's themed icons, in black and white with the theme. For an app without such a shape it is made from its own icon, by light and dark, as Android's launcher does.
- Spec choice of Claude, not yet seen by Chris: if the app crashes twice within a minute, it starts without Godot and models and shows a still picture of the tiger, so search and the app list always work. Android's own launcher stays installed.
- Spec choice of Claude, not yet seen by Chris: portrait only, because Godot inside an Android app does not support turning the screen.

## Build order (accepted by Chris on 2026-12-24)
0. A trial app on the Pixel 9, thrown away afterwards. The numbers are Claude's proposal.

   | Question | Good enough | Otherwise |
   |---|---|---|
   | Godot and Flutter in one app, also when Android switches between light and dark | an hour of use without a crash | search and app list in Kotlin; back to Chris (D19) |
   | Tiger while Qwen writes on the same chip | 50 frames/s or more | Qwen on the processor, or the tiger moves less while thinking |
   | Back to the tiger from another app | within 1 second, and after an evening of use at most 3 | a still picture until the tiger is there |
   | Models in memory | other apps in use are not closed, the launcher is not either | close the models sooner; smaller hearing model |
   | From the end of Chris's sentence to the first sound | 3 seconds, 7 for the first one | shorter answers, spoken sentence by sentence |
   | Echo: the tiger does not interrupt itself on the phone's speaker, at media volume and at call volume | 20 answers in a row | Chris chooses: call volume, or a tap to interrupt (D4, D11) |
   | Qwen's Dutch, and hearing Dutch | Chris finds 7 of 10 answers fine | a larger model; back to Chris (D9) |
   | Installing and updating about 2.1 GB through Obtainium | works twice in a row | back to Chris (D20) |
1. The launcher without a voice: home screen, tiger, search, app list, contacts, start after a crash. Chris uses it daily from here on.
2. The conversation: hearing, Qwen, speaking, bubble, interrupting.
3. Once AIO's agent exists: actions, messages, AIO's screens.

## Changes after the critic, accepted by Chris on 2026-12-24
- C1: hearing, Qwen and speaking run in a process of their own, closed when idle or when memory runs short. If they crash or are ended, the home screen, search and app list stay.
- C2: the start after repeated crashes uses a plain app list and search in Kotlin, without Flutter, Godot and models. The app counts how it ended with Android's `ApplicationExitInfo`.
- C3: a small speech detector (Silero VAD) is added. Parakeet v3 cannot tell by itself when Chris starts or stops.
- C4: the language of an answer is recognised the way the desktop tiger does it, or Dutch would be read with English sounds.
- C5: a switch between light and dark, or of text size, recolours the running app instead of restarting it, because Godot can start only once per process.
- C6: the screen goes off as usual; only during a conversation it stays on.
- C7: LICENSE, NOTICE and a screen with licences: Chatterbox (MIT) and Parakeet (CC-BY-4.0) ask for it. The avatar repository has no licence for the tiger yet.
- C8: tried in step 0: the home gesture while already at home may open the app list.

## AIO, as its SPEC.md stood on 2026-12-24 (~/repositories/aio)
- Chris's own app for mail, calendar, contacts and chat, on Chris's own server. Client in Flutter, for desktop and Android.
- It designs an agent of its own: started with `ask`, answers streamed as text, steps, sources, a screen or a confirm card. A change only happens after `confirm` from a paired device within 15 minutes. Models: Anthropic or OpenAI-compatible, with a monthly spending cap.
- It keeps a permanent connection on Android with a foreground service, without Google push.
- Build order: 0 to 2 (components, desktop slice, real mail) are committed; 3 is the phone, 4 search and the agent, 5 Signal, 6 calendar and contacts, 7 WhatsApp. So the AIO phone app and the AIO agent do not exist yet.
- Not in its spec: voice, and acting on the phone itself (opening apps, alarms, calls, reading the phone's notifications).

## Facts that bind the design
- Phone: Pixel 9 with GrapheneOS (Android 17), 1080x2424, 120 Hz. No Google certification, so developer verification does not apply; installing goes through Obtainium.
- Measured on it: lean tiger 60 frames/s moving; above an empty screen +176 mA resting (about 4% an hour), +43 mA asleep at 10 frames/s (about 1%). Godot needs `swappy_mode=0`.
- Godot can be embedded in a Kotlin app (`GodotFragment`, AAR 4.8.0). One engine per process; automatic resizing and rotation are unsupported and may crash.
- One app can probably hold both the home and the assistant role (nothing in AOSP `roles.xml` forbids it; untested). Home gives access to sensitive notifications, such as login codes. Assistant gives SMS, call log, overlay, and may start the microphone from the background. Chris must pick the assistant in Settings.
- Acting in other apps: Android's own APIs (intents, notifications, calendar, contacts) are open. An accessibility service reads and taps almost any app; GrapheneOS advises against third-party ones. AppFunctions and Computer Control are for preinstalled assistants only.
- Agent on the server: a Claude Code channel (research preview, custom ones need a development flag, can relay permission questions) or the Agent SDK (Python or TypeScript, API key for an own app).
- On the phone, offline: LiteRT-LM models with tool calling; sherpa-onnx with Parakeet v3 hears Dutch and English; Chatterbox speaks both in the desktop app. Speed of these on the Pixel 9 is unmeasured.
- Small models for the phone, checked 2026-12-24: LiteRT-LM v0.21.0 (2026-12-17; Kotlin "Stable"). Gemma 4 E2B: Apache-2.0, a 2482 MB download, on a Samsung S26 Ultra 52 tokens/s on the graphics chip and 47 on the processor, first word after 0.3 and 1.8 s (its model card, https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm). Smaller, also Apache-2.0: Qwen3.5 0.8B (487 to 965 MB; its card, https://huggingface.co/litert-community/Qwen3.5-0.8B, reports that the 487 MB file runs on the graphics chip of a Pixel 9) and 2B (about 2 GB). No Pixel 9 speed for Gemma 4 E2B and no comparison of their Dutch were found; both have to be tried on the phone.
- Push without Google: ntfy or UnifiedPush from the own server; delivery details not checked yet.

## Open for the first version
- Under which licence the repository, with the tiger in it, is published

## Open until AIO's agent exists (D7)
- What the agent may do alone, and what it must ask first
- Whether the launcher has its own paired connection to AIO or goes through the AIO app (follows from D6)
- How the phone reaches it, and what works offline
- Which data may leave the phone
- Wake word, later or never

## Sources
The tiger test app was thrown away; its results are above.

# HomePlay

**A pair of eyes is enough to say "I'm here."**

HomePlay is a 3D HomeView that lives on your Mac desktop. Most of the time it stays quiet and watches you; when you move closer, it lights up with timers, music, or new messages right beside its eyes. You handle what you need there and go straight back to your work. Late at night, it falls asleep before you do.

[简体中文](README.zh-Hans.md) · [Website](https://homeplay.aaronlau.me/en/2.0/) · [44s Demo Film (shot before 1.0)](https://www.bilibili.com/video/BV1rTnz6YEmM/) · [A History of Widgets](https://homeplay.aaronlau.me/en/history/)

<img src="assets/github/hero-v2.gif" alt="The home screen pulls back from the eyes to the whole device" width="720">

[Download 2.0 beta 10](https://github.com/surfine/HomePlay/releases/download/v2.0.0-beta.10/HomePlay-2.0-beta10-macOS-arm64.zip) · [Stable 1.0.8](https://github.com/surfine/HomePlay/releases/download/v1.0.8/HomePlay-macOS-arm64.zip)

Requires macOS 14 or later on Apple silicon. Both builds are signed with a Developer ID, notarized by Apple, and licensed under GPL-3.0-or-later. **2.0 beta 10** is a preview build and may contain bugs; **1.0.8** is the stable release.

- **1.0 (`main` branch):** the 3D desk pet, watch faces, and real CarPlay from your iPhone.
- **2.0 ([`beta`](https://github.com/surfine/HomePlay/tree/beta) branch):** adds the full HomeView interface, including a Home Screen, apps, Live Activities, face recognition, and ClioTalk.

## Put it on the desk

1. Unzip the download, drag `HomePlay.app` into **Applications**, and open it.
2. Follow the setup prompts for language, permissions, iPhone, and appearance.
3. For CarPlay, plug your iPhone into the Mac once with a cable and tap **Trust**, then **Pair**. Once the CarPlay screen appears, you can unplug; future connections use Wi-Fi. If Wi-Fi does not connect right away, toggle Wi-Fi off and on once in your iPhone's Control Center.

Tested on an iPhone SE (1st generation, Lightning, iOS 15) and an iPhone 18 Pro (USB-C, iOS 27). If you test another model, please [open an issue](https://github.com/surfine/HomePlay/issues) with your iPhone model and iOS version.

The [44-second demo film](https://www.bilibili.com/video/BV1rTnz6YEmM/) was shot before 1.0, so a few faces look different now. The 2.0 screenshots on the [website](https://homeplay.aaronlau.me/en/2.0/) were captured directly from the app using demo data.

## Controls

Pull down on the eyes to go to the Home Screen, or pull down and hold to open the app switcher. Press and hold the eyes (or `F5`) to talk to ClioTalk. Live Activities sit right beside the eyes; tap one to expand it, and it shrinks back on its own when done.

| Action | How to do it |
|---|---|
| Go to the Home Screen | Pull down on the eyes |
| Open the app switcher | Pull down on the eyes and hold |
| Talk to ClioTalk (2.0) / Siri (1.0.8) | Press and hold the eyes, or hold `F5` |
| Open Control Center | Swipe down from the top right |
| Switch between CarPlay and Home | Press `Space` |
| Navigate CarPlay | Arrow keys, `Tab`, or `Return` |
| Change the watch face | Press and hold the screen |
| Open Settings | Right-click, or press `⌘,` |

You can drag the body to rotate it and double-click to face front, pinch (or `⌥` + scroll) to resize, three-finger drag (or `⌘` + drag) to move the window, and double-tap with two fingers to open the body. On 1.0.8, press firmly on the screen (Force Click) to enter CarPlay, or right-click CarPlay to pause it. When you return Home in 2.0, CarPlay keeps playing and appears beside the eyes.

Mouse, trackpad, and keyboard all work, and on a touch Mac or in Sidecar your fingers can tap, swipe, hold, and pinch while the eyes follow along.

## What 2.0 puts on the glass

> Note: Beta 7 through beta 10 updated parts of the interface since beta 6 (beta 8 replaces the 👀 capsule above the Home Screen and apps with a hidden handle; beta 9 moves large numerals and the capsule to system `NSGlassEffectView` Clear glass and reworks the Live Activity expanded card; beta 10 mainly fixes bugs); see the [beta 10 release notes](https://github.com/surfine/HomePlay/releases/tag/v2.0.0-beta.10) for the latest changes.

- **Home Screen & Widgets:** Hold an icon for half a second to jiggle and arrange icons or drag one onto another to create folders. Same-size widgets stack and rotate by time of day. Choose from four appearances (light, dark, clear, tinted), with no Dock and the App Library on the last page. Mac desktop widgets, including iPhone widgets mirrored to your Mac, can sit on this Home Screen too.
- **Liquid Glass:** Uses macOS's native Liquid Glass where supported; on older systems, HomePlay draws its own glass. Native Liquid Glass, on-device speech, and on-device models require macOS 26 or later.
- **Control Center:** Swipe down from the top right for Now Playing, Mac output volume, screen brightness, a Pomodoro focus timer, Guest mode, the follow-me camera, and CarPlay.
- **Faces & Eras:** Press and hold the screen to switch between Photos, Modular, Typograph, Flow, Weather, Calendar, Days Together, Black, Island, and 1988 System 6. On Island, choose 1988 (1-bit pixels), 2002 (Aqua blue jelly), or 2026 (glass) while keeping the same expressive eyes.
- **Built-in Apps:**
  - **Weather:** Animated sky and rain, using approximate location via Open-Meteo.
  - **Music & Lyrics:** Full-screen Sing mode and synced lyrics via LRCLIB (sends track title, artist, and duration; can be turned off).
  - **Recipes:** Drag, paste, or copy a recipe page from your iPhone to turn it into large, room-readable steps. Tap a time inside any step to start a timer beside the eyes.
  - **Messages:** Reply by voice (transcribed locally on your Mac). HomePlay reads your message aloud and waits for confirmation before sending via AppleScript; reading requires Full Disk Access, and if delivery isn't confirmed it tells you without retrying.
  - **FaceTime & Find My:** Pick a contact in FaceTime to place the call through FaceTime on your Mac; Find My shows this Mac on an approximate map and hands off other devices or Play Sound to Apple's Find My app.
  - **Home:** Displays thermostats and cameras when paired with the HomePlay Home helper (not included in the public download; otherwise explains why and opens Apple's Home app).
  - **Intercom:** Hold to talk for up to 30 seconds, playing through your Mac or a chosen AirPlay speaker (not HomePod Intercom).
  - **Games & Video:** Opens games installed on your Mac; YouTube plays audio only, while other video plays both picture and sound.
- **Profiles, AirDrop & Second Screen:** Each person gets their own Home Screen, appearance, playlists, and reminders (switch via avatar or say "I'm …" to ClioTalk). AirDrop to your Mac raises a card to send photos, pages, or recipes to your iPhone (falling back to Messages when CarPlay blocks AirDrop). You can also turn a spare iPhone or iPad into a second HomeView under **Settings › iPhone & iPad** over encrypted local Wi-Fi (runs as a web page; requires your Mac to stay awake and the device not to auto-lock).

More apps (CarPlay, Timers, World Clock, Safari, Contacts) are listed in the [beta 6 release notes](https://github.com/surfine/HomePlay/releases/tag/v2.0.0-beta.6) and on the [2.0 website](https://homeplay.aaronlau.me/en/2.0/).

## ClioTalk asks first

Swipe down from the top center, press and hold the eyes, or hold `F5` to speak. Your Mac transcribes your speech locally, and only the text is sent to the model:

1. **It listens:** Audio stays in memory and is never saved to disk.
2. **It answers:** Replies stay temporary unless you tap **Keep**.
3. **It asks first:** Any message, reminder, or calendar event in your name is read aloud and sent only after you say yes.

Store an Anthropic or DeepSeek API key in your Keychain, run a local model with LM Studio, or use Apple Intelligence's on-device model on macOS 26+. ClioTalk includes a monthly spending cap starting at \$5 USD and stops automatically when reached.

## Who is in front of the Mac

Face recognition stays off until you enable **Follow Me** and **Recognise People**. Your Mac computes general facial feature numbers locally without saving photos or writing faces to logs (these numbers are general image features, not a security lock).

You can enroll up to six people, starting with the Mac's owner, by looking at the camera and turning your head slightly to each side. Guests and unrecognized faces see the default Home Screen, keeping Messages, Photos, and Calendars private to the owner.

## Why a screen on the desk

Mac already has notifications and desktop widgets, but notifications disappear and widgets hide behind open windows. HomePlay stays visible without pulling you out of what you are doing:

| | Where updates go | Getting back to work |
|---|---|---|
| Notification | A banner, then gone | Open the app |
| Widget | On the desktop, behind windows | Click through to find it |
| HomePlay | A dedicated screen in view | Glance, act, return |

Microsoft Research explored this idea in 2001 with Sideshow ([2001 report](https://www.microsoft.com/en-us/research/publication/sideshow-providing-peripheral-awareness-of-important-information/), [CSCW 2002 paper](https://www.microsoft.com/en-us/research/publication/designing-and-deploying-an-information-awareness-interface-2/)). Instead of a sidebar, HomePlay puts that always-on glanceable screen on your desk—and lets an idle iPhone or iPad act as a second SideShow. You can read more about how widgets moved from Dashboard back to the desktop in [A History of Widgets](https://homeplay.aaronlau.me/en/history/).

## Privacy & Permissions

HomePlay has no accounts and sends no telemetry. Network requests happen only when you enable a feature: Weather sends an approximate location to Open-Meteo, ClioTalk sends transcripts to your chosen model, and Lyrics sends track title, artist, and duration to LRCLIB (which you can disable).

| Permission | When it is requested | If you decline |
|---|---|---|
| Camera | Enabling Follow Me or Room Light | The pet runs normally |
| Microphone | Starting a CarPlay call or ClioTalk | CarPlay display and touch still work |
| Bluetooth | First-time iPhone pairing | USB still works |
| Local Network | Receiving the CarPlay video stream | CarPlay cannot connect |
| Approximate Location | Opening the Weather face for the first time | Shows the last city or stays blank |
| Calendar | Enabling the Calendar face | Other faces still work |
| Automation | Enabling Mac Now Playing | Other features still work |
| Full Disk Access | Reading Messages | Messages remain unread |

Camera frames stay on your Mac and are never saved or uploaded. Wireless CarPlay Wi-Fi credentials are stored locally with `0600` permissions without reading the system Keychain, while your ClioTalk API key is stored in the Keychain.

## Current limits (2.0 beta)

See the [beta 10 release notes](https://github.com/surfine/HomePlay/releases/tag/v2.0.0-beta.10) for the latest status. Currently:
- Liquid Glass, on-device speech, and on-device models require macOS 26 or later.
- Cloud ClioTalk requires your own API key.
- FaceTime and Find My hand off to their Mac apps; paired iPhones/iPads run as a web page and require the Mac to stay awake.
- HomePlay renders its own UI, while the CarPlay stream comes directly from your iPhone.

## Build from source

`main` builds 1.0 (matching 1.0.8); check out the [`beta`](https://github.com/surfine/HomePlay/tree/beta) branch for 2.0 using the same steps.

You need macOS 14+, the Swift 6 toolchain, and `opus` / `speexdsp` (`brew install opus speexdsp`, or set `HOMEPLAY_OPUS_LIB` and `HOMEPLAY_SPEEX_LIB` to your own static libraries). This source snapshot does **not** include Apple's HomeView USDZ; place `apple-homeview.usdz` in `Sources/homeplay-pet/Resources/` for the 3D body to load (the signed release already bundles it).

```sh
swift build -c release
B=.build/release

$B/homeplay-receiver --source auto --ssid '<Wi-Fi name>' --port 8788
$B/homeplay-pet --endpoint ws://127.0.0.1:8788

$B/session-tests && $B/iap2-offline-tests
```

Running CarPlay from a source build requires `identity.pk8` and `certificate.p7b` via `--identity-dir <dir>` or `HOMEPLAY_IDENTITY_DIR` (you are responsible for their source and usage rights). The pet alone, `--source window`, and `--source h264` do not need an identity, and the tools never print or upload it.

| Target | What it builds |
|---|---|
| `homeplay-pet` | 3D RealityKit pet that displays the receiver stream and forwards touch input |
| `homeplay-receiver` | CarPlay receiver supporting `auto` (USB then wireless), `wireless`, `usb`, `window`, and `h264` |
| `homeplay-verify` | Test client that connects to the receiver and writes one decoded frame to PNG |
| `session-tests`, `iap2-offline-tests` | Offline test suites for session control and iAP2 |

You can pass `--style` (`island`, `photos`, `modular`, `analog`, `flow`, `weather`, `calendar`, `growth`, `black`, `system6`) and `--face` (`idle`, `happy`, `love`, `wink`, `thinking`, `annoyed`, `surprised`, `worried`, `sleepy`, `asleep`) directly to `homeplay-pet`.

### Documentation

| Document | What it covers |
|---|---|
| [Wireless pairing](docs/wireless.md) | iAP2 handshake, Wi-Fi credentials, and troubleshooting |
| [Performance](docs/performance.md) | Render loop, idle behavior, and power measurements |
| [Room light](docs/room-light.md) | Optional camera-based ambient light estimation |
| [HomeView study](docs/homeview-study.md) | Proportions and official USDZ structure |
| [CarPlay notes](docs/carplay-best-practices.md) | Receiver behavior and edge cases |

[`docs/evidence/`](docs/evidence/) and [`docs/design-drafts/`](docs/design-drafts/) are earlier studies rather than current screenshots.

## License

GPL-3.0-or-later (see [`LICENSE`](LICENSE)). CarPlay session control was rewritten in Swift following MacPlay and LIVI, with credits in [`NOTICE`](NOTICE).

HomePlay is a personal project and is not affiliated with, endorsed by, or certified by Apple Inc. CarPlay and HomeView are trademarks of Apple Inc.

Each publish to this repository is a single snapshot commit. If you hit a bug, please [open an issue](https://github.com/surfine/HomePlay/issues) with your macOS version, HomePlay version, and steps to reproduce.

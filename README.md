<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <img src="assets/logo-light.svg" alt="tinyasr.app" height="110">
  </picture>
</p>

<h3 align="center">Live captions and dictation for your Mac. Offline.</h3>

<p align="center">
  <a href="https://github.com/mahimairaja/tinyasr.app/releases/latest"><img src="https://img.shields.io/github/v/release/mahimairaja/tinyasr.app?style=flat-square&labelColor=0d1117&color=ff3b55" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B%2C%20Apple%20Silicon-79c0ff?style=flat-square&labelColor=0d1117" alt="macOS 15 or later, Apple Silicon">
  <img src="https://img.shields.io/badge/runs-on%20device-7ee787?style=flat-square&labelColor=0d1117" alt="Runs on device">
  <img src="https://img.shields.io/badge/license-Apache--2.0-d2a8ff?style=flat-square&labelColor=0d1117" alt="Apache-2.0 license">
</p>

<p align="center"><img src="assets/demo.gif" alt="Illustration of captions over a video, then dictation into a note" width="800"></p>

A small menu bar app. It puts captions on anything your Mac plays, and it types what you say into any app. Speech never leaves your Mac: it runs [tinyasr.blood](https://github.com/mahimairaja/tinyasr.blood), [TinyASR](https://github.com/dkaraush/tinyasr)'s speech model on the Mac GPU.

## Install

1. Download `TinyASR.zip` from the [latest release](https://github.com/mahimairaja/tinyasr.app/releases/latest), unzip it and move `TinyASR.app` to Applications.
2. The app is not signed with an Apple developer certificate, so macOS blocks it the first time. Open it once, then go to System Settings > Privacy & Security and click **Open Anyway**. Or run `xattr -dr com.apple.quarantine /Applications/TinyASR.app`.
3. On first launch it downloads the speech model (34 MB) from [Hugging Face](https://huggingface.co/mahimairaja/tinyasr.blood). The menu bar icon shows the progress.

You need an Apple Silicon Mac on macOS 15 or later.

## Use it

| | |
|---|---|
| **Dictate** | Hold **⌥ Space**, talk, let go. Each sentence is typed where your cursor is as soon as it is final. A red wave on the right of the screen shows it is listening. |
| **Captions** | Press **⌃⌥C**, or choose Captions in the menu. Words show as they are spoken, the sentence before sits above. |
| **Move the captions** | Drag the box anywhere, on any display. It remembers the spot. Double-click it to put it back. |
| **Caption Style** | Dark or Light, in the menu. |

In our tests the first word shows about 0.45 s after it is spoken, and dictation finishes typing about 0.1 s after you let go.

**Languages:** English, Spanish, Italian and Portuguese. The model knows only these four, so other languages come out wrong.

## Permissions

macOS asks once for each:

- **System Audio Recording**, so captions can hear what your Mac plays.
- **Microphone**, for dictation.
- **Accessibility**, so dictation can type into other apps. Until it is on, your words are put on the clipboard instead.

Nothing is recorded or saved, and the only network use is the one-time model download.

## Build from source

```sh
TOOL=path/to/tinyasr-blood ./build.sh   # tinyasr-blood from the tinyasr.blood release
./check.sh                              # speaks a few sentences and checks captions and dictation hear them
open build/TinyASR.app
```

Builds with the Xcode command line tools, no Xcode project. Each local build is signed ad hoc, so macOS asks for the permissions again after a rebuild.

## Credits

- Speech engine: [tinyasr.blood](https://github.com/mahimairaja/tinyasr.blood), Apache-2.0, a port of [TinyASR](https://github.com/dkaraush/tinyasr) by dkaraush, Apache-2.0.
- Silence detection: [Silero VAD](https://github.com/snakers4/silero-vad), MIT.
- Model training data: [YODAS v3](https://huggingface.co/datasets/espnet/yodas3) by ESPnet, CC BY 3.0.

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

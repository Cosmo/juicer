# Juicer

Juicer frees CPU, GPU, disk I/O and network for apps when macOS runs on a Raspberry Pi. It turns off visual effects, animations and background work that a Pi can't spare, either one switch at a time or with a preset.

Switches that haven't been confirmed on macOS 26 or 27 carry a note in their info popover saying so.

## Download

1. Download **Juicer.zip** from the [latest release](https://github.com/Cosmo/juicer/releases/latest), open it and move Juicer to your Applications folder. It needs macOS 26 or later.
2. Open Juicer. macOS blocks it the first time, because the app isn't notarized by Apple.
3. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway** next to Juicer.

GitHub builds every release from the source code in this repository. After an update, you may have to allow Juicer in Full Disk Access again.

## Presets

| Preset | What it does |
| --- | --- |
| **Lite** | Visual effects, animations, telemetry, ad privacy, Tips, Game Center, App Store campaigns, Safari preloading and previews, and features that don't fit a Pi (Siri, Apple Intelligence, Continuity, Handoff, AirDrop, hibernation). You keep search, Photos and automatic updates. |
| **Max** | Lite plus Spotlight indexing and importers, Photos and media analysis, Live Text, proactive and Biome/ML helpers, translation and dictation, App Store updates, Screen Time, Family controls, stickers and call transcription, Trial experiments, wake for network, Safari Quick Website Search, background tab tile release and web push, HomeKit, News/TV/Live Activities and widgets. |
| **Apple Defaults** | Turns off every switch Juicer changed and restores the values it saved. Settings you changed yourself stay as they are. |

Opt-in switches (1080p output, Shortcuts services, no macOS updates, Time Machine off, limiting iCloud sync, Media Library and iOS device sync, iCloud Photos sync, Mail, Messages and FaceTime, Find My, Safari Safe Browsing and password breach checks) are never part of Lite or Max.

## How it works

- Juicer reads every switch from the system each time it opens or refreshes. Changes made in System Settings show up too.
- Nothing changes until you click **Apply**.
- Before it turns a switch on for the first time, Juicer saves the current value to `~/Library/Application Support/Juicer/saved-values.json`. Turning the switch off restores that value. Preference keys without a saved value are deleted, so macOS uses its own default.
- All switches that need admin rights (Spotlight, `pmset`, Time Machine, system preferences) run behind one macOS password prompt per Apply.
- Juicer restarts the Dock or Finder itself when a switch needs it. It tells you when apps need relaunching or you need to log out.
- Some switches can only be changed in System Settings (Live Text, Apple Intelligence, iCloud, Screen Time). Juicer lists them and opens the right pane.
- Juicer never turns off SIP or AMFI and never touches the system volume.

## Building

Needs Xcode 27 or later. The app targets macOS 26 and later.

```bash
xcodebuild -project Juicer.xcodeproj -scheme Juicer build
```

```bash
xcodebuild -project Juicer.xcodeproj -scheme Juicer test
```

Or open `Juicer.xcodeproj` in Xcode and run the **Juicer** scheme. The app isn't sandboxed, because it changes other apps' preferences and runs system tools. Reduce Transparency, Reduce Motion and Safari preference switches need Full Disk Access for Juicer.

The bundle identifier is `com.devranuenal.juicer`.

## Layout

| Path | Contents |
| --- | --- |
| [Juicer/Catalog/](Juicer/Catalog/) | The switch model and the catalog of every switch |
| [Juicer/Engine/](Juicer/Engine/) | Reading state, saving values, building and running apply and revert steps |
| [Juicer/System/](Juicer/System/) | Running commands, the admin prompt, and display and wallpaper access |
| [Juicer/App/](Juicer/App/) and [Juicer/Views/](Juicer/Views/) | The SwiftUI app |
| [JuicerTests/](JuicerTests/) | Tests with a fake system, plus one test that runs the real `defaults` tool on a temporary file |

## Adding a switch

1. Add an entry to [Catalog.swift](Juicer/Catalog/Catalog.swift) with a stable kebab-case ID, what it saves and what the user loses.
2. Pick a mechanism: `prefs` for `defaults` keys, `pmset`, `spotlightIndexing`, `launchAgents`, `timeMachine`, `display`, `solidWallpaper`, or `settingsPane` when there's no reliable key.
3. Set the level (`lite`, `max` or `optIn`), the risk, and the follow-up (Dock restart, Finder restart, relaunch, log out).
4. Mark it `unverified` until it has been confirmed on macOS 26 or 27 (shown in the info popover as "Not yet confirmed on this version of macOS.").
5. Run the tests. `CatalogTests` checks IDs, presets and admin flags.

## Releasing

Push a tag with the version, such as `v0.1`. [The release workflow](.github/workflows/release.yml) runs the tests, builds the app with that version and publishes it. Starting the workflow by hand on GitHub builds the app without publishing it.

## License

Juicer is available under the [MIT License](LICENSE).

<p align="center">
  <img src="Assets/MousePilot-App-Icon.png" width="150" alt="MousePilot icon">
</p>

<h1 align="center">MousePilot</h1>

<p align="center">
  A free, native macOS utility that maps two mouse side buttons to Spaces, Mission Control, navigation, and other system actions.
</p>

<p align="center">
  <a href="https://github.com/mubseoul/MousePilot/releases/latest">Download latest release</a>
  ·
  <a href="#build-from-source">Build from source</a>
  ·
  <a href="#privacy">Privacy</a>
</p>

## What it does

MousePilot turns the two extra buttons on a typical mouse into configurable macOS controls. The defaults are:

- Side button 1 / Button 4 → Previous Desktop
- Side button 2 / Button 5 → Next Desktop

Each side button can instead perform:

- Previous or Next Desktop
- Back or Forward
- Mission Control or App Exposé
- Show Desktop
- Switch App
- Spotlight
- Pass Through

## Configuration

1. Open MousePilot and grant Accessibility permission.
2. Click **Detect…**, then press the physical side button for that row.
3. Choose the action from the menu.
4. Click **Test** to run the action without pressing the mouse.
5. Optionally enable **Start MousePilot at login**.

MousePilot automatically swaps assignments if both rows detect the same physical button. Its status strip also reports unassigned extra buttons, making unusual mouse numbering easy to diagnose.

## Installation

Download the latest ZIP from [Releases](https://github.com/mubseoul/MousePilot/releases), extract it, and move `MousePilot.app` to `/Applications`.

MousePilot is independently distributed and ad-hoc signed. On first launch, macOS may require you to right-click the app and choose **Open**. Accessibility approval is required because the app must receive side-button events and dispatch the configured system action.

## How Space switching works

MousePilot reads the active macOS symbolic-hotkey binding for Spaces and dispatches its exact key code and modifier mask. This supports both the standard Mission Control bindings and user-customized shortcuts.

This mechanism uses the private `SkyLight` framework. It is appropriate for a small independently distributed utility, but it is not compatible with Mac App Store distribution.

## Build from source

Requirements:

- macOS 13 or newer
- Apple Command Line Tools (`xcode-select --install`)

```sh
git clone https://github.com/mubseoul/MousePilot.git
cd MousePilot
chmod +x build.sh
./build.sh
```

Artifacts are written to `dist/`. By default, the script builds a universal Apple Silicon and Intel binary. Set `ARCHS=arm64` or `ARCHS=x86_64` to build one architecture.

The build runs its behavior tests, validates the bundle signature, and checks both generated ZIP archives.

## Privacy

MousePilot has no analytics, telemetry, advertising, or network code. It listens only for `otherMouseDown` and `otherMouseUp` events. It does not record typing, ordinary clicks, files, browsing, or screen contents.

Settings are stored locally with macOS user defaults. Start at Login uses a per-user LaunchAgent pointing to the installed app.

## Acknowledgements

MousePilot’s symbolic-hotkey approach was informed by the excellent open-source research in [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix), particularly its handling of macOS Spaces and Mission Control bindings. MousePilot’s implementation and interface are independent.

The app icon was generated with OpenAI image generation; the retained prompt is in [ICON-PROMPT.md](ICON-PROMPT.md).

## License

[MIT](LICENSE)

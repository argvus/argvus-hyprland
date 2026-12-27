---
title: Keyboard shortcuts
description: Find the shortcuts provided by the ARGVUS Hyprland configuration.
---

Open **Control Center → Desktop & Input → Keyboard Shortcuts**, or run `argvus control-center keybindings`.

## What the page does

**All Shortcuts** searches and groups the active keybinding manifest. You can select a binding, edit its key combination, capture a new combination, enable or disable a configurable binding and restore all shortcuts from the page's restore action. A shortcut must contain a non-modifier key; the editor normalizes names such as Super/Win, Ctrl, Alt, Shift, arrows, function keys and media keys. `SUPER + Y` opens **ARGVUS Wallpapers**.

Official shortcut changes are stored in `$XDG_CONFIG_HOME/argvus/config/keyboard_shortcuts.json`, represented by `/keyboard_shortcuts` in the logical model; the generated Hyprland fragment is written below `~/.config/argvus/data/generated/hypr/`. A disabled shortcut is represented by `null`. Keys are stable English config keys, independent of the selected locale: a manifest ID such as `window.close` maps to `close_window`, while `window.drag_mouse` maps to `drag_window__floating_window_only`. The old `/hyprland/keybindings` section and `keybindings.toml` are migration-only. ARGVUS schedules a session reload only when the projection plan reports a real change.

**Create Shortcuts** creates a global keyboard shortcut independently of the packaged manifest. Supply a description, keys and either a command or a supported Lua dispatcher (for example `window.float` with JSON arguments `{"action":"toggle"}`). **Create** saves and applies it, then selects it in **All Shortcuts → Custom Shortcuts**. Cancel or `Esc` discards the draft. Creation and capture do not execute the command.

Custom shortcuts can be edited, enabled/disabled and deleted with confirmation. Conflicts with enabled shortcuts in the same context require replacement confirmation; protected bindings cannot be replaced. Restoring official defaults preserves custom records. If restoring would collide with an active custom shortcut, change or disable that custom shortcut first. Custom definitions are stored under `/hyprland/custom_shortcuts` in `$XDG_CONFIG_HOME/argvus/config/hyprland.json`. The generated `data/generated/hypr/custom-shortcuts.lua` is loaded with the existing protected loader; invalid registrations are logged without aborting the rest of the configuration. Save failures preserve the draft; application failures report that the record was saved and can be retried.

Run `argvus control-center shortcuts create` or `argvus control-center shortcuts list` to open either page. For advanced submaps, mouse bindings or flags, [`bindings.lua`](/docs/argvus-hyprland/hyprland-overrides/) remains available. Never edit the generated fragments.

## Current reference

The base JSON manifest is under `/usr/share/argvus/hyprland/`. The active user override is not a replacement manifest: it changes the entries selected in Control Center. This is why a version-specific, manually copied list can become stale.

Some useful built-in actions include moving focus and workspaces, toggling floating windows, screenshots and recording, opening the launcher/terminal, changing appearance, locking the session, controlling media and reloading Hyprland. The default bindings are listed in the [default shortcut table](#default-shortcut-table) below; the Control Center page shows the bindings as they are currently configured.

`SUPER + Shift + R` is the explicit runtime reload: it reloads Hyprland and restarts the ARGVUS taskbar, Control Panel and Widget Telemetry services. Configuration-driven reloads remain conditional and skip the graphical reload when the canonical state is unchanged.

## Default shortcut table

The table lists the bindings of the base manifest (`/usr/share/argvus/hyprland/keybindings.json`) with their default keys. Your own changes in Control Center replace the keys shown here for the affected bindings, and disabled bindings do not run.

### Navigation

| Shortcut | Description |
| --- | --- |
| `SUPER + Left Arrow` | Focus tiled window by direction |
| `SUPER + Right Arrow` | Focus tiled window by direction |
| `SUPER + Up Arrow` | Focus tiled window by direction |
| `SUPER + Down Arrow` | Focus tiled window by direction |
| `SUPER + CTRL + Left Arrow` | Cycle focus between windows (tiled and floating) |
| `SUPER + CTRL + Right Arrow` | Cycle focus between windows (tiled and floating) |

### Workspaces

| Shortcut | Description |
| --- | --- |
| `ALT + Tab` | Go to the next workspace |
| `CTRL + ALT + Right Arrow` | Moving between work areas |
| `CTRL + ALT + Left Arrow` | Moving between work areas |
| `Mouse extra button (mouse:276)` | Moving between work areas |
| `Mouse side button (mouse:275)` | Moving between work areas |
| `SUPER + 1` | Workspace 1 |
| `SUPER + 2` | Workspace 2 |
| `SUPER + 3` | Workspace 3 |
| `SUPER + 4` | Workspace 4 |
| `SUPER + 5` | Workspace 5 |
| `SUPER + 6` | Workspace 6 |
| `SUPER + 7` | Workspace 7 |
| `SUPER + 8` | Workspace 8 |
| `SUPER + 9` | Workspace 9 |
| `SUPER + CTRL + 1` to `SUPER + CTRL + 9` | Opens the project in that position of `argvus projects` |
| `SUPER + Shift + 1` | Move window to desktop 1 |
| `SUPER + Shift + 2` | Move window to desktop 2 |
| `SUPER + Shift + 3` | Move window to desktop 3 |
| `SUPER + Shift + 4` | Move window to desktop 4 |
| `SUPER + Shift + 5` | Move window to desktop 5 |
| `SUPER + Shift + 6` | Move window to desktop 6 |
| `SUPER + Shift + 7` | Move window to desktop 7 |
| `SUPER + Shift + 8` | Move window to desktop 8 |
| `SUPER + Shift + 9` | Move window to desktop 9 |

### Windows

| Shortcut | Description |
| --- | --- |
| `SUPER + S` | Maximize window (toggle) |
| `SUPER + Q` | Close window |
| `SUPER + Shift + Space` | Enable/Disable Floating Window |
| `SUPER + F` | Full screen window |
| `SUPER + E` | Split vertical/horizontal toggle |
| `SUPER + W` | Group/Ungroup into tabs |
| `SUPER + Tab` | Focus and raise the next window (Floating Windows only) |
| `SUPER + Shift + Left Arrow` | Move window |
| `SUPER + Shift + Right Arrow` | Move window |
| `SUPER + Shift + Up Arrow` | Move window |
| `SUPER + Shift + Down Arrow` | Move window |
| `SUPER + Left mouse button (mouse:272)` | Drag window (floating window only) |
| `SUPER + Right mouse button (mouse:273)` | Window resize mode (floating window only) |
| `SUPER + R` | Enter window resize mode (floating window only) |

ARGVUS applications, such as Control Center, Password Generator and System Monitor, close at once. Terminals, AI agents and terminal file managers ask for confirmation while something is running.

### Applications

| Shortcut | Description |
| --- | --- |
| `SUPER + Enter` | Terminal |
| `SUPER + [` | Terminal scratchpad (dropdown on a special workspace; press again to hide) |
| `SUPER + Space` | File Manager |
| `SUPER + CTRL + Space` | ARGVUS System Monitor (floating window) |
| `SUPER + Shift + D` | Removable devices menu |
| `SUPER + Shift + F` | ARGVUS Focus (Pomodoro and focus sessions) |
| `SUPER + Shift + C` | ARGVUS Clock (clock, timers and alarms) |
| `SUPER + D` | Program Launcher |
| `SUPER + B` | Default Browser |
| `SUPER + C` | Calculator |
| `SUPER + ALT + S` | SSH host picker (`argvus ssh`) |
| `SUPER + ALT + N` | Snippet picker (`argvus snippets`) |
| `SUPER + ALT + G` | Project picker, then git TUI (lazygit or gitui) in the chosen project (`argvus git`) |

### Media

| Shortcut | Description |
| --- | --- |
| `XF86AudioRaiseVolume` | Volume up |
| `Volume Down` | Volume down |
| `Mute` | Mute |
| `Brightness Up` | Brightness up |
| `Brightness Down` | Brightness down |
| `Play/Pause` | Play/Pause |
| `Next Track` | Next track |
| `Previous Track` | Previous track |
| `Stop` | Stop track |

### Screenshots and recording

| Shortcut | Description |
| --- | --- |
| `Print` | Open ARGVUS Capture (`argvus capture`) |
| `SHIFT + Print` | Open the capture history (`argvus capture history`) |
| `SUPER + Print` | Capture the focused window, with no click needed (`argvus capture image window`) |
| `SUPER + Shift + Print` | Capture the focused monitor (`argvus capture image monitor`) |
| `SUPER + G` | Start, pause or resume screen recording (`argvus capture video toggle`) |
| `SUPER + Shift + G` | Stop and save screen recording (`argvus capture video stop`) |

See [ARGVUS Capture](/docs/components/argvus-capture/) for the keys in the overlay, the preferences and the files it creates.

### Session

| Shortcut | Description |
| --- | --- |
| `SUPER + L` | Lock system (`argvus lock`) |
| `SUPER + escape` | ARGVUS Lifecycle (`argvus-lifecycle`) |
| `SUPER + Shift + R` | Reload Hyprland |
| `SUPER + Shift + S` | Turn monitor off/on (not suspend system) |
| `SUPER + Shift + L` | ARGVUS Lock Timeout (`argvus idle-timeout`) |
| `SUPER + ALT + W` | Toggle Keep Awake |

### System

| Shortcut | Description |
| --- | --- |
| `SUPER + Shift + ?` | ARGVUS Keybindings (`argvus keybindings`) |
| `SUPER + F1` | Open About ARGVUS |
| `SUPER + ALT + C` | Open Control Center |
| `SUPER + P` | Color Picker |
| `SUPER + .` | ARGVUS Emoji (`argvus emoji-picker`) |
| `SUPER + H` | Clipboard History |

`↑ / ↓` Navigate · `Tab` Switch panel · `/` Search · `Esc` Close

### Widgets

| Shortcut | Description |
| --- | --- |
| `SUPER + ,` | Open/Close notification sidebar |
| `Middle mouse button (mouse:274)` | Open/Close notification sidebar |
| `SUPER + Backspace` | Show/hide taskbar (fade); in Floating Windows, also the ARGVUS Dock |
| `SUPER + Shift + W` | ARGVUS Weather (`argvus weather`) |
| `SUPER + ALT + Up Arrow` | Move taskbar to top |
| `SUPER + ALT + Down Arrow` | Move taskbar to bottom |

### Appearance

| Shortcut | Description |
| --- | --- |
| `SUPER + Y` | ARGVUS Wallpapers |
| `SUPER + Shift + T` | Open theme selector |
| `SUPER + Shift + A` | Open accent color picker |
| `SUPER + Shift + M` | Open Sticky/Spaced mode picker |
| `SUPER + F5` | Toggle between the ARGVUS Dark and ARGVUS Light themes |
| `SUPER + F6` | Toggle animations |
| `SUPER + Shift + B` | Open brightness selector and Night Light toggle |

### Resize mode (after SUPER + R)

These shortcuts work only while resize mode is active. `Esc` or `Enter` leaves the mode.

| Shortcut | Description |
| --- | --- |
| `Right Arrow` | Resize |
| `Left Arrow` | Resize |
| `Up Arrow` | Resize |
| `Down Arrow` | Resize |
| `Shift + Right Arrow` | Move window |
| `Shift + Left Arrow` | Move window |
| `Shift + Up Arrow` | Move window |
| `Shift + Down Arrow` | Move window |
| `escape` | Exit resize mode |
| `Enter` | Exit resize mode |


See [Windows and layout](/docs/argvus-hyprland/windows-and-layout/) for floating and workspace behavior and [Control Center](/docs/components/argvus-control-center/) for the settings workflow.

## Night Light

**SUPER + Shift + B** keeps the `appearance.brightness` action in the canonical keybinding manifest. Its GTK brightness picker also offers Night Light when Hyprsunset is available. Configure temperature (1000–20000 K) and local start/end times in **Control Center > Desktop & Input > Displays > Night Light**. The quick action uses the shared CLI and does not reload Hyprland or change generated Lua.


With the optional argvus-ai package installed, SUPER + A opens the AI agents menu. The binding respects app.ai user overrides and disappears after package removal and compositor reload. Until reload the guarded action is inactive.


The optional argvus-ai package owns /usr/share/argvus/ai/hyprland.lua. Hyprland loads it safely before user overrides; removing the module removes its bind on reload. The Hyprland package provides a Pacman hook which touches only the system configuration timestamp after module installation/upgrade/removal, triggering native autoreload. If autoreload is disabled or a separate user root config is used, reload that configuration explicitly. The Control Center catalog includes app.ai with the same default keys and localized label; the binding remains inactive without the optional module.


## Packages terminal

These keys apply inside **Control Center > System Administration > Packages**, rather than to Hyprland globally. `F8` reopens the transaction terminal, `Esc` hides it without stopping the process, `Shift+PageUp/PageDown` scroll history, `Shift+End` returns to live output and `Ctrl+C` interrupts the focused child. ARGVUS Keybindings includes the same keys.

In Packages, `/` focuses the top **Search** bar. `Enter` there submits Official/AUR installation searches; removal and update lists filter as you type. `Down` moves to results, `Up` on the first result returns to Search, and `Esc` in Search preserves the query and returns to the list. Enter on a result performs its package action.

### Monitor-local workspace navigation

Next/previous cycles existing numeric workspaces, then named workspaces and projects in native-name order, on the focused monitor only. Taskbar scrolling uses the monitor under the pointer. Cycling wraps; special workspaces are excluded and an open special workspace pauses navigation. Numeric shortcuts retain global IDs. Assignments remain in `/displays/workspaces`.

`argvus config workspace-cycle next|previous [--monitor focused|cursor]`

## Launcher and Search

`SUPER + D` → `argvus launcher`

The main launcher uses Quickshell/QML with a local Rust search engine. It searches applications, open windows, settings, actions, projects, SSH hosts, files and shortcuts. With the files source enabled, file search scans the user's HOME folder automatically and excludes system folders such as .config and .cache. Only names and paths are indexed, never document contents. Recent files depend on the XDG recent-file registry. Hidden files are excluded by default, and directory symlinks are not followed.

`/default_apps/launcher`: `argvus` (ARGVUS), `rofi` (legacy ARGVUS), `<program> --show drun` (external).

**ARGVUS Clipboard** · `argvus clipboard` · `Super + H` · `↑` `↓` (Navigate) · `/` (Search) · `Enter` (Copy) · `Delete` (Clear history) · `Esc` (Close)

**Super+Alt+D** reveals and focuses the ARGVUS Dock in Floating Windows.

## ARGVUS Password Generator

**ARGVUS Password Generator** · `argvus password-generator` · `Super + Shift + P`

Control Center → Desktop & Input → Keyboard Shortcuts → All Shortcuts

### OCR

- `Super+Ctrl+Print` → `argvus ocr` (the region is selected in ARGVUS Capture, in Text mode)
- `Super+Ctrl+D` → `argvus dictation toggle`
- `Super+Ctrl+S` → Screen reader (by Orca) · `argvus-assistive-tools`

# facet

A dark, geometric desktop built on [Quickshell](https://quickshell.org) and
[Hyprland](https://hypr.land): chamfered panels, hairline borders, one cold accent and
sheared meters. It runs as a second login session next to GNOME and shares its
wallpaper and pinned apps.

## What's on screen

- **Bar, left:** the facet mark (click it to open the launcher), workspace pips, and
  your GNOME dash favorites (read live from `org.gnome.shell favorite-apps`).
- **Bar, center:** the focused window's title.
- **Bar, right:** memory, 1-minute load and download rate, like GNOME's Vitals
  extension (click for every sensor: CPU, memory, temperatures, fans, voltages,
  network, storage); the tray; then volume, battery and clock (click for quick
  settings: volume and brightness sliders, Wi-Fi, power mode, microphone, Bluetooth,
  suspend / log out / restart / power off, which take two clicks).
- **Desktop:** `~/.background-image`, the same file GNOME shows, cross-faded whenever
  the `wallpaper-regen` timer replaces it. If the file is missing, a procedural
  hexagon pattern with a large clock stands in.

## Layout

| Path | What it is |
| --- | --- |
| `shell/` | The Quickshell config. `shell.qml` is the entry point. |
| `shell/Theme.qml` | Every color, font and metric. Start here to change the look. |
| `hypr/hyprland.lua` | Hyprland config (Lua, Hyprland 0.55+). Its colors and gaps mirror `Theme.qml`. |
| `bin/facet` | CLI that starts the session and drives the shell. |

Shell components: `Wallpaper`, `Bar` (`Mark`, `Workspaces`, `Pinned`, `Vitals`,
`Tray`, `Status`, `QuickSettings`), `Launcher` and `Notifications`. `Sensors` runs
`shell/scripts/sensors.sh`, which prints one JSON line of readings every few seconds.
`Ui` holds state shared across components and the `panel` IPC target. Primitives:
`ChamferRect`, `Meter`, `Slider`, `Tile`, `Popout`, `Section`, `StatRow`, `Label`.

## Running

On NixOS via anixpkgs, enable `machines.features.quickshellDesktop` and pick
**Facet** at the login screen. The session runs `facet session`, which starts
Hyprland with `hypr/hyprland.lua`, which runs `facet run` to start the shell.

Machine-specific Hyprland settings (monitor layout, input devices) go in
`~/.config/facet/local.lua`, which the config loads last if it exists.

After the feature is first enabled, **reboot before choosing Facet**. A deploy doesn't
restart GDM (that would end your current session), and the running GDM can list the
new session but can't start it until it restarts. Later updates don't need a reboot:
the session always starts the current system's `facet`.

If a login gets stuck on a blank screen, switch to a text console with
`Ctrl+Alt+F3`, log in, and run `sudo systemctl restart display-manager` to get
back to the login screen. Logs are kept in `~/.local/state/facet/`, since the
runtime log directories don't survive a reboot: `session.log` (start-hyprland),
`hyprland.log` (copied when the session ends normally) and `shell.log` (Quickshell).

## Iterating

Inside a running facet session:

```sh
cd ~/dev/ui/sources/facet
facet dev            # restart the shell from this checkout
```

Quickshell watches the files and reloads on every save, so QML edits show up
immediately. `facet log` follows the shell's log (QML errors land there), and
`facet run` goes back to the installed copy.

Hyprland changes can be checked without logging in:

```sh
Hyprland --verify-config --config hypr/hyprland.lua
```

## Keys

| Key | Action |
| --- | --- |
| `Super` (tap) / `Super + Space` | Launcher (also: click the mark, or right-click the desktop) |
| `Super + Return` | Terminal |
| `Super + Q` | Close window |
| `Super + 1..0` / `Super + Shift + 1..0` | Go to / move window to workspace |
| `Super + V` / `Super + F` | Toggle floating / fullscreen |
| `Super + Shift + R` | Restart the shell |
| `Super + Shift + E` | Exit Hyprland |

Clicking a workspace pip focuses it, scrolling over the pips cycles workspaces, and
scrolling over the volume meter changes the volume. The bar dropdowns can also be
toggled with `facet ipc call panel toggle quick` or `... toggle vitals`.

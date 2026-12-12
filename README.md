# facet

A dark, geometric desktop built on [Quickshell](https://quickshell.org) and
[Hyprland](https://hypr.land): chamfered panels, hairline borders, one cold accent,
sheared meters, and a procedurally drawn wallpaper.

## Layout

| Path | What it is |
| --- | --- |
| `shell/` | The Quickshell config. `shell.qml` is the entry point. |
| `shell/Theme.qml` | Every color, font and metric. Start here to change the look. |
| `hypr/hyprland.lua` | Hyprland config (Lua, Hyprland 0.55+). Its colors and gaps mirror `Theme.qml`. |
| `bin/facet` | CLI that starts the session and drives the shell. |

Shell components: `Wallpaper` (dot grid, hexagons, desktop clock), `Bar` (`Mark`,
`Workspaces`, window title, `Tray`, `Status`), `Launcher`, `Notifications`,
plus the primitives `ChamferRect`, `Meter` and `Label`.

## Running

On NixOS via anixpkgs, enable `machines.features.quickshellDesktop` and pick
**Facet** at the login screen. The session runs `facet session`, which starts
Hyprland with `hypr/hyprland.lua`, which runs `facet run` to start the shell.

Machine-specific Hyprland settings (monitor layout, input devices) go in
`~/.config/facet/local.lua`, which the config loads last if it exists.

After the feature is first enabled, **reboot before choosing Facet**. A deploy doesn't
restart GDM (that would end your current session), and the running GDM can list the
new session but can't start it until it restarts.

If a login gets stuck on a blank screen, switch to a text console with
`Ctrl+Alt+F3`, log in, and run `sudo systemctl restart display-manager` to get
back to the login screen. Each session's logs are kept in `~/.local/state/facet/`
(`session.log` and Hyprland's own `hyprland.log`), since Hyprland's runtime log
directory doesn't survive a reboot.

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
| `Super + Space` | Launcher |
| `Super + Return` | Terminal |
| `Super + Q` | Close window |
| `Super + 1..0` / `Super + Shift + 1..0` | Go to / move window to workspace |
| `Super + V` / `Super + F` | Toggle floating / fullscreen |
| `Super + Shift + R` | Restart the shell |
| `Super + Shift + E` | Exit Hyprland |

Clicking a workspace pip focuses it, scrolling over the pips cycles workspaces, and
scrolling over the volume meter changes the volume (click to mute).

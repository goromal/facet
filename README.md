# facet

A black, Tron-like desktop, lit in cyan, green, red, gold or white, built on
[Quickshell](https://quickshell.org) and [Hyprland](https://hypr.land): chamfered neon panels, glowing window edges and sheared
meters. It runs as a login session alongside GNOME, shares its pinned
apps and icon theme, and manages windows the GNOME way: one workspace, floating
windows with title bars, and an overview of every window.

![The Facet desktop: the bar, a terminal, and the drone flying over the wallpaper](docs/screenshot.png)

## What's on screen

- **Bar, left:** the mark, your logo from `$FACET_LOGO` tinted in the accent color (click it for the
  overview); a button that opens the look panel, with the color themes
  (see **Color themes**) and a scrolling strip of wallpapers (see **Desktop**); a capture button that remembers the open
  windows (see **Window capture**); and your GNOME dash favorites (read live from
  `org.gnome.shell favorite-apps`).
- **Bar, center:** the focused window's title, in the alert color.
- **Bar, right:** memory, 1-minute load and download rate, like GNOME's Vitals
  extension (click for every sensor: CPU, memory, temperatures, fans, voltages,
  network, storage); the tray; then volume, battery and clock (click for quick
  settings: volume and brightness sliders, Wi-Fi, power mode, microphone, Bluetooth,
  suspend / log out / restart / power off, which take two clicks; and All settings).
  The arrow on the Wi-Fi tile lists the networks in range, to connect to or disconnect
  from, and asks for a password when one is needed. The list opens by itself when
  Wi-Fi is on but not connected.
- **Settings:** GNOME Settings, launched as if under GNOME (it refuses to start
  otherwise), from quick settings or the launcher's "Settings" entry
  (`apps/facet-settings.desktop`, shown only in Facet). Its service-backed panels
  work: Wi-Fi, network, Bluetooth, sound, power, printers, users, date and time,
  default apps, online accounts. Displays, Mouse & Touchpad, Keyboard and Appearance
  configure GNOME Shell and do nothing here.
- **Launcher and overview** hide entries meant for other desktops (`OnlyShowIn` /
  `NotShowIn`) or whose `TryExec` isn't installed (`shell/scripts/hidden-apps.sh`).
- **Desktop:** the wallpaper picked in the carousel (or with `facet wallpaper N`),
  cross-faded when it changes and kept across logins. Facet has its own image,
  `~/.local/state/facet/wallpaper.png`, and pauses the `wallpaper-regen` timer that
  rotates GNOME's until logout. The carousel lists what `wallpaper-regen --list`
  prints; without that command the panel offers only the themes. If the image is missing, a procedural
  hexagon pattern with a large clock stands in.
- **Drone:** a small quadrotor, drawn in profile as a 3D model, parked on a pad on the
  desktop. When the pointer is over bare desktop it spins up, takes off and chases the
  pointer through a PID controller with acceleration and speed limits and a little
  actuator lag, banking into its acceleration and leaving a thin trail in the alert color that fades
  over three seconds. When the pointer moves onto a window, the bar or a panel, it
  flies home, lands and spins down. Left-click the desktop to send it home and keep
  it there, and again to fly. Right-click the desktop to move its
  pad, which ripples into place (saved in `~/.local/state/facet/drone-home.json`). It
  lives in the wallpaper surface, so it never draws over windows. Once it's parked and
  its trail has faded, nothing animates, so it costs nothing. Each monitor has its own
  drone and pad.
- **Windows:** everything floats and opens centered. Apps that don't draw their own
  title bar get one from the hyprbars plugin, with GNOME's minimize / maximize / close
  buttons; double-click it to maximize. Apps that draw their own title bar maximize
  with their own button, as they ask to. Drag any edge or corner to resize, the top
  edge (above the title bar) included. Drag a window against the left or right screen
  edge to fill that half, or against the top edge to maximize; an accent-colored outline previews
  where it will land, as on GNOME. Dragging a maximized window out restores its size
  with the spot you grabbed still under the pointer. The focused window has an accent-colored
  glowing border.
- **Focus** is click-to-focus, as on GNOME: hovering and scrolling reach the window
  under the pointer, but the keyboard follows only clicks.
- **Dragging:** every title bar drags. Apps that draw their own title bar (Files,
  Chrome, VS Code) ask the compositor to move or resize them (`xdg_toplevel.move` /
  `.resize`), which Hyprland 0.55 doesn't implement; the `facet-csd` plugin in
  `plugin/` handles those requests with Hyprland's own drag. Super + drag works on
  any window. The plugin also turns those apps' minimize button
  (`xdg_toplevel.set_minimized`, which Hyprland ignores) into facet's minimize. It
  also provides the top-edge resize (Hyprland's border grab stops at a window's own
  area, below the hyprbars title bar) and the edge snapping: it announces the
  offered snap as a `facetsnap` IPC event, which `shell/SnapPreview.qml` draws, and
  on release calls `facet.snap()` in `hypr/hyprland.lua`.
- **Menus:** near-black with accent-colored hover, in Facet only. The GTK 3 and GTK 4 user CSS
  (home-manager) import `~/.local/state/facet/gtk{3,4}-menus.css`, which
  `facet session` creates at login (from the templates in `gtk/`) and deletes at logout.
  They link to files in the runtime dir, so a crash can't leave them behind for GNOME.
- **App windows:** Files and other GTK apps keep the system's look in cyan. In the
  other themes they use a recolored copy of the system's GTK theme (Nordic), made at build time by
  `gtk/recolor.py`, and Nordzy icons with matching folders. This too is in Facet only.
- **Terminal:** in every theme but cyan, a Terminator plugin (`terminator/`) replaces the default
  profile's colors, also in open terminals. Cyan and other sessions use the configured ones.
- **Pointer:** a minimalist swept-wing shape, two halves with a thin gap, white and
  the accent color with a black outline so it shows on any background
  (`Facet-cursors-cyan`, `-green` and so on; other
  shapes such as text and resize are copied from Adwaita so each theme is
  self-contained, because Hyprland loads inherited themes in path order and would
  let Adwaita's pointer win). Hyprland's sync of its cursor theme into GNOME's
  settings is off, so GNOME keeps its own pointer.
- **Lock screen** (Super+L, the Lock button, 10 idle minutes, before suspend, or
  `loginctl lock-session`): black, the logo in white with an accent glow, and a password
  field checked through the `facet-lock` PAM service.
- **Screenshots** (`facet screenshot`, on the Print key): saved to
  `~/Pictures/Screenshots` with GNOME's file names, copied to the clipboard, and
  announced with a notification.
- **Window capture** (the bar's capture button, `facet windows save`): records each
  window's app, position, size and maximized/minimized state in
  `~/.local/state/facet/windows.json`, replacing the previous capture. At the next
  login Facet relaunches those apps and puts each window back as it appears, then
  forgets the capture, so later logins start clean until you capture again. Apps
  reopen their own content: Chrome brings back its windows and tabs when set to
  "Continue where you left off", and Facet reopens Chrome's app windows (which
  Chrome skips) at the URLs it reads from Chrome's app session.
- **Overview** (tap Super): live thumbnails of every window, minimized ones included.
  Click a window (or use the arrow keys and Enter) to bring it forward; hover it for a
  close button. Start typing to search applications instead.

## Color themes

```sh
facet theme          # the next theme: cyan, green, red, gold, white
facet theme red      # a particular one
```

The panel under the bar's circular arrow button has the same choice as buttons.

The choice is saved in `~/.local/state/facet/theme` and kept across logins. The shell,
drone, window borders, title bars and pointer change at once, and so do Files and GTK 3
apps, with their menus and icons (`gtk/menus-reload.c`). Other GTK 4 apps change when
they are next started, and keep the system's icons; some apps may keep the old pointer
until then. Alerts are pink-red, or amber in the red theme so that they stand out.

The launcher's app icons and the wallpaper stay the same in every theme.

To change a palette or add one, edit `shell/themes.json`; every theme needs the same
keys, and `icons` can name an icon theme, or `folders` give a color for
generated ones (`Facet-icons-NAME`). `glow` can replace the accent in the window glow. Terminal colors go in `terminator/colors.json`. A new theme's pointer and GTK theme are generated
when the package is built.

## Layout

| Path | What it is |
| --- | --- |
| `shell/` | The Quickshell config. `shell.qml` is the entry point. |
| `shell/themes.json` | The color palettes. The shell, Hyprland, GTK menus and pointer all use them. |
| `shell/Theme.qml` | Every font and metric, and the selected palette. Start here to change the look. |
| `hypr/hyprland.lua` | Hyprland config (Lua, Hyprland 0.55+). Its gaps mirror `Theme.qml`. |
| `bin/facet` | CLI that starts the session and drives the shell. |
| `lib/chrome-apps.py` | Reads Chrome's open app windows for window capture. |
| `plugin/` | `facet-csd`, a Hyprland plugin for client-side title-bar drags. |
| `terminator/` | Terminal colors for the themes other than cyan, and the Terminator plugin that applies them. |
| `gtk/` | GTK 3 / GTK 4 menu styling and window recoloring for the Facet session, and the module that reloads them live. |
| `cursor/` | Generator for the `Facet-cursors-*` pointer themes (built by the package). |
| `docs/` | The screenshot shown above. |

Shell components: `Wallpaper` (with `Drone`), `Bar` (`Mark`, `Pinned`, `Vitals`, `Tray`, `Status`,
`QuickSettings`), `Overview`, `Launcher` and `Notifications`. `Apps` and `AppList`
are the app search shared by the overview and the launcher. `Sensors` runs
`shell/scripts/sensors.sh`, which prints one JSON line of readings every few seconds.
`Ui` holds state shared across components and the `panel` IPC target. Primitives:
`ChamferRect`, `NeonPanel`, `Meter`, `Slider`, `Tile`, `Popout`, `Section`, `StatRow`,
`Label`.

## Running

On NixOS via anixpkgs, enable `machines.features.quickshellDesktop`. That makes
**Facet** the default session at the login screen; GNOME stays selectable there (the
login screen also remembers the last session you chose). The session runs
`facet session`, which starts Hyprland with `hypr/hyprland.lua`, which runs
`facet run` to start the shell.

Machine-specific Hyprland settings (monitor layout or scale, input devices) go in
`~/.config/facet/local.lua`, which the config loads last if it exists. If an app ends
up with two title bars (its own plus facet's), add a rule there:

```lua
hl.window_rule({ name = "my-app-own-bar", match = { class = "^my-app$" }, ["hyprbars:no_bar"] = true })
```

The session gets plugin paths from `FACET_HYPRBARS` and `FACET_CSD` and the logo from
`FACET_LOGO` (all set by the anixpkgs package). Without them, windows lack
server-side title bars, client-side title bars don't drag, and the mark is a
hexagon.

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
| `Super` (tap) / `Super + Tab` | Overview (also: click the mark) |
| `Super + Space` | Launcher |
| `Alt + Tab` / `Alt + Shift + Tab` | Switch windows |
| `Super + Up` / `Super + Down` | Maximize / restore |
| `Super + Left` / `Super + Right` | Fill the left / right half |
| `Super + H` | Minimize (restore it from the overview) |
| `Super + Q` / `Alt + F4` | Close window |
| `Super + L` | Lock |
| `Print` / `Shift + Print` / `Alt + Print` | Screenshot of an area (drag; Escape cancels) / the monitor / the focused window |
| `Super + drag` / `Super + right-drag` | Move / resize any window |
| `Super + F` | Fullscreen |
| `Super + Return` | Terminal |
| `Super + Shift + R` | Restart the shell |
| `Super + Shift + E` | Exit Hyprland |

Scrolling over the volume meter changes the volume. The bar dropdowns can also be
toggled with `facet ipc call panel toggle quick` or `... toggle vitals`.

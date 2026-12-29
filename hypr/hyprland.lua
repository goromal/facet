-- facet: Hyprland configuration (Lua config, Hyprland 0.55+).
-- Colors come from shell/themes.json; gaps mirror shell/Theme.qml.
-- Machine-specific settings (monitors, input devices, extra window rules)
-- belong in ~/.config/facet/local.lua, which is loaded last if it exists.
--
-- Window management follows GNOME rather than Hyprland's tiling defaults: one
-- workspace, floating windows with title bars, Super+arrows to maximize and snap
-- halves, Alt+Tab to switch, and a minimize that the overview can undo.

local terminal = "terminator"
local mainMod = "SUPER"

local function readFile(path)
    local f = path and io.open(path, "r")
    if not f then return "" end
    local text = f:read("a")
    f:close()
    return text
end

-- The palette selected with `facet theme`, which reloads this config. The session
-- exports FACET_THEMES (the path of shell/themes.json, one flat object per theme).
local themes = readFile(os.getenv("FACET_THEMES"))
local stateHome = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") or "") .. "/.local/state"
local theme = readFile(stateHome .. "/facet/theme"):match("%a+") or "cyan"
local function paletteOf(name) return themes:match('"' .. name .. '"%s*:%s*(%b{})') end
local palette = paletteOf(theme)
if not palette then
    theme = "cyan"
    palette = paletteOf(theme) or ""
end

-- A palette color as Hyprland's rgba(); alpha is two hex digits. White if the palette
-- can't be read, so that a color can never stop the session from starting.
local function color(name, alpha)
    local hex = palette:match('"' .. name .. '"%s*:%s*"#(%x+)"') or "ffffff"
    return "rgba(" .. hex .. (alpha or "ff") .. ")"
end

-- Height of the shell's top bar plus its margins (Theme.gap + Theme.barHeight),
-- which the half-screen snaps keep clear of.
local barReserve = 44
-- Height of the hyprbars title bar, which sits above a window's own area.
local titleBarHeight = 28

-- Apps that draw their own title bar and buttons (GTK4/libadwaita, Chromium and
-- Electron) get no hyprbars bar, or they would have two. Entries are exact window
-- classes, or prefixes when they end in ".*".
local ownTitleBar = { "org.gnome.*", "com.github.PintaProject.Pinta", "google-chrome", "chromium.*", "code", "Code" }

local function drawsOwnTitleBar(class)
    for _, c in ipairs(ownTitleBar) do
        if c:sub(-2) == ".*" then
            if class:sub(1, #c - 2) == c:sub(1, -3) then return true end
        elseif class == c then
            return true
        end
    end
    return false
end

local function ownTitleBarRegex()
    local alternatives = {}
    for _, c in ipairs(ownTitleBar) do
        local prefix = c:sub(-2) == ".*"
        local literal = (prefix and c:sub(1, -3) or c):gsub("%.", "\\.")
        table.insert(alternatives, literal .. (prefix and ".*" or ""))
    end
    return "^(" .. table.concat(alternatives, "|") .. ")$"
end

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    -- GNOME runs this panel at 100%; Hyprland's "auto" picks 150%, which makes
    -- every app larger than on GNOME.
    scale    = 1,
})

-- The facet pointer (cursor/make_cursor.py); other shapes come from Adwaita.
hl.env("XCURSOR_THEME", "Facet-cursors-" .. theme)
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")

hl.on("hyprland.start", function()
    hl.exec_cmd("facet portals")
    hl.exec_cmd("facet windows restore")
    hl.exec_cmd("facet run")
end)

hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 10,
        border_size = 1,
        col = {
            active_border   = color("accent"),
            inactive_border = color("line"),
        },
        resize_on_border = true,
        extend_border_grab_area = 12,
        hover_icon_on_border = true,
        layout = "dwindle",
        -- Floating windows snap to screen edges and to each other when dragged.
        snap = {
            enabled = true,
            window_gap = 12,
            monitor_gap = 16,
        },
    },

    decoration = {
        rounding = 6,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,
        -- An accent-colored glow around the focused window; inactive windows cast none.
        shadow = {
            enabled = true,
            range = 14,
            render_power = 2,
            -- White would outshine the window, so that palette has a dimmer glow.
            color = color(palette:match('"glow"') and "glow" or "accent", "22"),
            color_inactive = 0x00000000,
        },
        blur = {
            enabled  = true,
            size     = 6,
            passes   = 3,
            noise    = 0.02,
            contrast = 1.0,
            vibrancy = 0.1,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },

    -- Hyprland otherwise copies its cursor theme into GNOME's settings
    -- (org.gnome.desktop.interface cursor-theme), changing GNOME's pointer too.
    cursor = {
        sync_gsettings_theme = false,
    },

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },

    input = {
        kb_layout    = "us",
        -- GNOME-style click-to-focus: hovering and scrolling reach the window
        -- under the pointer, but keyboard focus only moves on click. With
        -- Hyprland's default (1), merely passing over a background window gave
        -- it keyboard focus without raising it.
        follow_mouse = 2,
        touchpad = {
            natural_scroll = true,
        },
    },
})

-- Short, decisive motion: windows slide, nothing bounces.
hl.curve("snap",   { type = "bezier", points = { {0.2, 1},  {0.3, 1}  } })
hl.curve("linear", { type = "bezier", points = { {0, 0},    {1, 1}    } })

hl.animation({ leaf = "global",     enabled = true, speed = 5,   bezier = "snap" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 3.5, bezier = "snap",   style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2,   bezier = "linear", style = "popin 92%" })
hl.animation({ leaf = "border",     enabled = true, speed = 4,   bezier = "snap" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3,   bezier = "snap" })
hl.animation({ leaf = "layersIn",   enabled = true, speed = 3,   bezier = "snap",   style = "fade" })
hl.animation({ leaf = "layersOut",  enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "specialWorkspace", enabled = false })

-- Blur behind the translucent shell surfaces; ignore_alpha keeps the
-- transparent cut corners from being blurred into a rectangle.
for _, ns in ipairs({ "facet-bar", "facet-launcher", "facet-overview", "facet-notifications" }) do
    hl.layer_rule({
        name  = "blur-" .. ns,
        match = { namespace = ns },
        blur  = true,
        ignore_alpha = 0.3,
    })
end

-- Every window floats and opens centered, as on GNOME.
hl.window_rule({
    name   = "float-everything",
    match  = { class = ".*" },
    float  = true,
    center = true,
})

-- Plugins, whose paths the session exports (unset: that feature is absent):
--   FACET_HYPRBARS  title bars for apps that don't draw their own
--   FACET_CSD       lets apps with their own title bar move/resize their windows,
--                   which stock Hyprland doesn't implement (plugin/ in this repo)
for _, var in ipairs({ "FACET_HYPRBARS", "FACET_CSD" }) do
    local path = os.getenv(var)
    if path and path ~= "" then
        hl.plugin.load(path)
    end
end

-- The plugin's options and Lua API exist only once it has loaded.
if hl.plugin.hyprbars then
    local dispatch = function(lua) return "hyprctl dispatch '" .. lua .. "'" end

    hl.config({
        plugin = {
            hyprbars = {
                bar_height = 28,
                bar_color = color("surface", "ee"),
                ["col.text"] = color("text"),
                bar_text_font = "Space Grotesk",
                bar_text_size = 10,
                bar_text_align = "left",
                bar_padding = 12,
                bar_button_padding = 8,
                bar_part_of_window = true,
                bar_precedence_over_border = true,
                bar_blur = true,
                inactive_button_color = color("idle"),
                on_double_click = dispatch('hl.dsp.window.fullscreen({ mode = "maximized" })'),
            },
        },
    })

    -- Buttons are added right to left; GNOME's order is minimize, maximize, close.
    hl.plugin.hyprbars.add_button({
        bg_color = color("alert"), fg_color = color("surface"), size = 12, icon = "×",
        action = dispatch("hl.dsp.window.close()"),
    })
    hl.plugin.hyprbars.add_button({
        bg_color = color("accent"), fg_color = color("surface"), size = 12, icon = "□",
        action = dispatch('hl.dsp.window.fullscreen({ mode = "maximized" })'),
    })
    hl.plugin.hyprbars.add_button({
        bg_color = color("lineHi"), fg_color = color("surface"), size = 12, icon = "–",
        action = dispatch('hl.dsp.window.move({ workspace = "special:minimized", follow = false })'),
    })

    hl.window_rule({
        name  = "own-title-bar",
        match = { class = ownTitleBarRegex() },
        ["hyprbars:no_bar"] = true,
    })
end

-- Snapping, like GNOME's Super+Left/Right and its drag to a screen edge: "left" and
-- "right" fill that half of the screen below the shell's bar, "maximize" maximizes.
-- A global, so the facet-csd plugin can call it (hyprctl eval 'facet.snap("left")')
-- when a dragged window is dropped on an edge; shell/SnapPreview.qml draws the same
-- rectangles while dragging.
facet = facet or {}

function facet.snap(side)
    local m = hl.get_active_monitor()
    local win = hl.get_active_window()
    if not m or not win then return end
    if side == "maximize" then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "set" }))
        return
    end
    -- Window positions exclude the hyprbars title bar above them, so leave
    -- room for it or it ends up under the shell's top bar.
    local bar = (hl.plugin.hyprbars and not drawsOwnTitleBar(win.class or "")) and titleBarHeight or 0
    local gap = 10
    local top = m.y + barReserve + gap + bar
    local h = m.height - barReserve - 2 * gap - bar
    local w = math.floor((m.width - 3 * gap) / 2)
    local x = side == "left" and (m.x + gap) or (m.x + 2 * gap + w)
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset" }))
    hl.dispatch(hl.dsp.window.resize({ x = w, y = h }))
    hl.dispatch(hl.dsp.window.move({ x = x, y = top }))
end

local function snap(side)
    return function() facet.snap(side) end
end

-- New windows open centered below the shell's bar, but Hyprland centers only
-- the window's content: the hyprbars title bar above a tall window reached up
-- behind the shell's bar. Move such a window down to the same top edge as the
-- snaps, and shrink it first if it is taller than the room below the bar.
hl.on("window.open", function(win)
    local m = win.monitor
    if not m or not win.floating or win.fullscreen ~= 0 then return end
    local bar = (hl.plugin.hyprbars and not drawsOwnTitleBar(win.class or "")) and titleBarHeight or 0
    local gap = 10
    local top = m.y + barReserve + gap + bar
    local maxHeight = m.height - barReserve - 2 * gap - bar
    local window = "address:" .. win.address
    if win.size.y > maxHeight then
        hl.dispatch(hl.dsp.window.resize({ x = win.size.x, y = maxHeight, window = window }))
    end
    if win.at.y < top then
        hl.dispatch(hl.dsp.window.move({ x = win.at.x, y = top, window = window }))
    end
end)

-- Minimized windows sit on a special workspace that must stay hidden. Focusing one
-- (Alt+Tab, an app raising itself, ...) makes Hyprland show that workspace over the
-- normal one, where minimizing does nothing and the windows below can't be selected.
-- So a minimized window that gets the focus is restored instead.
local function isMinimized(workspace)
    return workspace ~= nil and workspace.name == "special:minimized"
end

local function afterEvent(callback)
    hl.timer(callback, { timeout = 1, type = "oneshot" })
end

-- Set while restoring, which itself moves the focus around.
local restoring = false

hl.on("window.active", function(win)
    if restoring or not win or not isMinimized(win.workspace) then return end
    restoring = true
    -- Showing the workspace focuses its last window before the one asked for, so
    -- look at which has the focus only once that has settled.
    afterEvent(function()
        local active, m = hl.get_active_window(), hl.get_active_monitor()
        if active and m and isMinimized(active.workspace) and isMinimized(m.active_special_workspace) then
            local window = "address:" .. active.address
            hl.dispatch(hl.dsp.window.move({ workspace = m.active_workspace.id, follow = false, window = window }))
            hl.dispatch(hl.dsp.focus({ window = window }))
            hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = window }))
        end
        restoring = false
    end)
end)

-- Hyprland can leave the focus on a window that was just minimized. Pass it to the
-- most recently used window still in view, if there is one.
hl.on("window.move_to_workspace", function(_, workspace)
    if not isMinimized(workspace) then return end
    afterEvent(function()
        local active, m = hl.get_active_window(), hl.get_active_monitor()
        if not active or not m or not isMinimized(active.workspace) then return end
        local next
        for _, w in ipairs(hl.get_workspace_windows(m.active_workspace.id)) do
            if w.mapped and (not next or w.focus_history_id < next.focus_history_id) then next = w end
        end
        if next then hl.dispatch(hl.dsp.focus({ window = "address:" .. next.address })) end
    end)
end)

local overview = "facet ipc call overview toggle"

hl.bind(mainMod .. " + Return",      hl.dsp.exec_cmd(terminal))
-- Tapping Super alone opens the overview, like GNOME's Activities.
hl.bind(mainMod .. " + Super_L",     hl.dsp.exec_cmd(overview), { release = true })
hl.bind(mainMod .. " + TAB",         hl.dsp.exec_cmd(overview))
hl.bind(mainMod .. " + SPACE",       hl.dsp.exec_cmd("facet ipc call launcher toggle"))
hl.bind(mainMod .. " + Q",           hl.dsp.window.close())
hl.bind("ALT + F4",                  hl.dsp.window.close())
hl.bind(mainMod .. " + L",           hl.dsp.exec_cmd("facet ipc call lock lock"))
hl.bind(mainMod .. " + SHIFT + E",   hl.dsp.exit())
hl.bind(mainMod .. " + SHIFT + R",   hl.dsp.exec_cmd("facet restart"))
hl.bind(mainMod .. " + F",           hl.dsp.window.fullscreen())

-- Screenshots, as on GNOME: an area, the whole monitor, or the focused window.
hl.bind("Print",                     hl.dsp.exec_cmd("facet screenshot area"))
hl.bind("SHIFT + Print",             hl.dsp.exec_cmd("facet screenshot screen"))
hl.bind("ALT + Print",               hl.dsp.exec_cmd("facet screenshot window"))

hl.bind(mainMod .. " + up",    hl.dsp.window.fullscreen({ mode = "maximized", action = "set" }))
hl.bind(mainMod .. " + down",  hl.dsp.window.fullscreen({ mode = "maximized", action = "unset" }))
hl.bind(mainMod .. " + left",  snap("left"))
hl.bind(mainMod .. " + right", snap("right"))
hl.bind(mainMod .. " + H",     hl.dsp.window.move({ workspace = "special:minimized", follow = false }))

-- Alt+Tab cycles windows and raises the one it lands on.
hl.bind("ALT + TAB", function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = true }))
    hl.dispatch(hl.dsp.window.bring_to_top())
end)
hl.bind("ALT + SHIFT + TAB", function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
    hl.dispatch(hl.dsp.window.bring_to_top())
end)

hl.bind(mainMod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"),                          { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"),                          { locked = true, repeating = true })

local home = os.getenv("HOME")
if home then
    local path = home .. "/.config/facet/local.lua"
    local f = io.open(path, "r")
    if f then
        f:close()
        dofile(path)
    end
end

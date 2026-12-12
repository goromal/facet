-- facet: Hyprland configuration (Lua config, Hyprland 0.55+).
-- Colors and gaps mirror shell/Theme.qml; change both together.
-- Machine-specific settings (monitors, input devices) belong in
-- ~/.config/facet/local.lua, which is loaded last if it exists.

local terminal = "terminator"
local mainMod = "SUPER"

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")

hl.on("hyprland.start", function()
    hl.exec_cmd("facet run")
end)

hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 10,
        border_size = 1,
        col = {
            active_border   = "rgba(7cc4ffee)",
            inactive_border = "rgba(252932ff)",
        },
        resize_on_border = true,
        layout = "dwindle",
    },

    -- Square corners and no drop shadows: edges come from 1px borders and gaps.
    decoration = {
        rounding = 0,
        active_opacity   = 1.0,
        inactive_opacity = 0.94,
        shadow = {
            enabled = false,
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

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },

    input = {
        kb_layout    = "us",
        follow_mouse = 1,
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
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.5, bezier = "snap",   style = "slidefade 12%" })

-- Blur behind the translucent shell surfaces; ignore_alpha keeps the
-- transparent cut corners from being blurred into a rectangle.
for _, ns in ipairs({ "facet-bar", "facet-launcher", "facet-notifications" }) do
    hl.layer_rule({
        name  = "blur-" .. ns,
        match = { namespace = ns },
        blur  = true,
        ignore_alpha = 0.3,
    })
end

hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.bind(mainMod .. " + Return",      hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + SPACE",       hl.dsp.exec_cmd("facet ipc call launcher toggle"))
-- Tapping Super alone opens the launcher too, like GNOME's Activities.
hl.bind(mainMod .. " + Super_L",     hl.dsp.exec_cmd("facet ipc call launcher toggle"), { release = true })
hl.bind(mainMod .. " + Q",           hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + E",   hl.dsp.exit())
hl.bind(mainMod .. " + SHIFT + R",   hl.dsp.exec_cmd("facet restart"))
hl.bind(mainMod .. " + V",           hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + F",           hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + J",           hl.dsp.layout("togglesplit"))

hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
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

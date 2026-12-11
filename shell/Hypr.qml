pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Dispatch helpers that work with both Hyprland config dialects. Hyprland 0.55+
// with a Lua config takes Lua dispatcher expressions instead of `name arg` strings.
Singleton {
    function focusWorkspace(id) {
        Hyprland.dispatch(Hyprland.usingLua
            ? `hl.dsp.focus({ workspace = ${id} })`
            : `workspace ${id}`);
    }

    function cycleWorkspace(delta) {
        const rel = delta > 0 ? "e+1" : "e-1";
        Hyprland.dispatch(Hyprland.usingLua
            ? `hl.dsp.focus({ workspace = "${rel}" })`
            : `workspace ${rel}`);
    }
}

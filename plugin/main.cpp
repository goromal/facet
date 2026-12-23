// facet-csd: let apps that draw their own title bar (GTK4/libadwaita, Chromium,
// Electron) move, resize and minimize their windows, as they can on GNOME.
//
// Those apps ask the compositor to start an interactive move or resize with the
// xdg_toplevel.move / .resize requests when their header or edge is dragged.
// Hyprland 0.55 installs no handler for either request, so the drags do nothing.
// This plugin installs handlers that start Hyprland's own mouse drag (the same one
// Super+drag uses) and end it when the mouse button is released.
//
// Their minimize button sends xdg_toplevel.set_minimized, which Hyprland records
// but otherwise ignores (it has no minimized state). The plugin moves the window
// to the hidden special:minimized workspace instead, like facet's own minimize
// button and Super+H; the overview brings it back. GTK 4 also disables its
// minimize button unless the compositor advertises the minimize capability,
// which Hyprland doesn't, so the plugin re-advertises the capabilities with it.
//
// It also lets a click raise a maximized window. Hyprland keeps every floating
// window focused since the maximize above the maximized one, even after the
// maximized window is focused again, so a maximized Chrome stayed behind the
// windows opened over it. Input disagreed with what was drawn: the focused
// maximized window took every click, even on the title bar buttons of the
// windows drawn over it, so their minimize did nothing. On GNOME the focused
// window comes to the front.
//
// It resizes windows from their top edge and top corners. Hyprland's border grab
// surrounds only a window's own area, and the hyprbars title bar sits above that
// area and takes its clicks, so those windows had no top edge to drag. The plugin
// claims a band of the same width as the border grab above each window's visible
// top (its title bar, if it has one) and the beside-the-bar part of its sides, and
// resizes from the top edge only, or the top corner near either end, as GNOME does.
//
// And it snaps windows dragged to a screen edge, as GNOME does: while a window is
// dragged, pushing the pointer against the left or right edge offers that half of
// the screen and the top edge offers a maximize. The plugin announces the offer as
// a "facetsnap" IPC event ("left,<monitor>", "right,<monitor>",
// "maximize,<monitor>" or "none"), which the shell draws as a preview, and applies
// it on release through facet.snap() in hyprland.lua, which owns the geometry.
//
// When a drag pulls a maximized window out, Hyprland restores its size and
// centers it on the pointer, so a window grabbed by its title bar ended up with
// the bar far above the pointer, often off the screen. The plugin puts the spot
// that was grabbed back under the pointer, as GNOME does: the same fraction of
// the width, and the same height below the top unless the restored window is too
// short for it.

#define WLR_USE_UNSTABLE

#include <linux/input-event-codes.h>

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/config/ConfigValue.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/desktop/view/Window.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/helpers/Monitor.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/supplementary/DragController.hpp>
#include <hyprland/src/layout/target/Target.hpp>
#include <hyprland/src/managers/EventManager.hpp>
#include <hyprland/src/managers/KeybindManager.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/managers/cursor/CursorShapeOverrideController.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/protocols/LayerShell.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/debug/log/Logger.hpp>

// The toplevel's protocol resource is private; plugins reach it the usual way.
#define private public
#include <hyprland/src/protocols/XDGShell.hpp>
#undef private

inline HANDLE PHANDLE = nullptr;

// True while a drag this plugin started is in progress.
static bool g_dragging = false;
// Mouse buttons currently held. A move/resize request that arrives after the
// button was released must be ignored, or the drag would never end.
static int g_buttonsHeld = 0;

static void beginDrag(eMouseBindMode mode) {
    Log::logger->log(Log::DEBUG, "[facet-csd] request mode={} held={} busy={}", (int)mode, g_buttonsHeld, g_layoutManager->dragController()->target() != nullptr);
    if (g_buttonsHeld == 0 || g_dragging || g_layoutManager->dragController()->target())
        return;
    CKeybindManager::changeMouseBindMode(mode);
    g_dragging = g_layoutManager->dragController()->target() != nullptr;
    Log::logger->log(Log::DEBUG, "[facet-csd] drag started={}", g_dragging);
}

static void endDrag() {
    if (!g_dragging)
        return;
    g_dragging = false;
    CKeybindManager::changeMouseBindMode(MBIND_INVALID);
    Log::logger->log(Log::DEBUG, "[facet-csd] drag ended");
}

static SP<CXdgToplevel> toplevelResource(PHLWINDOW window) {
    if (!window || !window->m_xdgSurface || !window->m_xdgSurface->m_toplevel)
        return nullptr;
    return window->m_xdgSurface->m_toplevel->m_resource;
}

static void hookWindow(PHLWINDOW window) {
    const auto resource = toplevelResource(window);
    if (!resource)
        return;

    resource->setMove([](CXdgToplevel*, wl_resource*, uint32_t) { beginDrag(MBIND_MOVE); });
    resource->setResize([](CXdgToplevel*, wl_resource*, uint32_t, xdgToplevelResizeEdge) { beginDrag(MBIND_RESIZE); });
    // Re-advertise the window-manager capabilities with minimize added. The
    // protocol requires a configure after a capability change.
    if (resource->version() >= 5) {
        wl_array caps;
        wl_array_init(&caps);
        for (const auto cap : {XDG_TOPLEVEL_WM_CAPABILITIES_FULLSCREEN, XDG_TOPLEVEL_WM_CAPABILITIES_MAXIMIZE, XDG_TOPLEVEL_WM_CAPABILITIES_MINIMIZE})
            *static_cast<uint32_t*>(wl_array_add(&caps, sizeof(uint32_t))) = cap;
        resource->sendWmCapabilities(&caps);
        wl_array_release(&caps);
        window->m_xdgSurface->scheduleConfigure();
    }

    resource->setSetMinimized([weak = PHLWINDOWREF{window}](CXdgToplevel*) {
        const auto w = weak.lock();
        Log::logger->log(Log::DEBUG, "[facet-csd] set_minimized from {:x}", (uintptr_t)w.get());
        if (!w)
            return;
        HyprlandAPI::invokeHyprctlCommand(
            "dispatch", std::format("hl.dsp.window.move({{ workspace = \"special:minimized\", follow = false, window = \"address:0x{:x}\" }})", (uintptr_t)w.get()));
    });
}

// --- Top-edge resize -------------------------------------------------------

struct STopResize {
    PHLWINDOWREF window;
    // The top edge always moves; a corner also moves that side.
    bool     left = false, right = false;
    Vector2D beginMouse;
    CBox     beginBox;
};
static std::optional<STopResize> g_topResize;

// The edges a press at `pos` would resize from the top, or nullopt if `pos` isn't
// in a window's top resize band.
struct STopEdges {
    PHLWINDOW window;
    bool      left, right;
};

static std::optional<STopEdges> topEdgesAt(const Vector2D& pos) {
    static auto PRESIZEONBORDER   = CConfigValue<Config::INTEGER>("general:resize_on_border");
    static auto PBORDERSIZE       = CConfigValue<Config::INTEGER>("general:border_size");
    static auto PBORDERGRABEXTEND = CConfigValue<Config::INTEGER>("general:extend_border_grab_area");
    if (!*PRESIZEONBORDER || g_pSessionLockManager->isSessionLocked() || !g_pInputManager->m_exclusiveLSes.empty())
        return std::nullopt;

    // The topmost window there, counting its title bar and border grab area.
    const auto w = g_pCompositor->vectorToWindowUnified(pos, Desktop::View::ALLOW_FLOATING | Desktop::View::RESERVED_EXTENTS | Desktop::View::INPUT_EXTENTS);
    if (!w || !w->m_isFloating || w->isFullscreen() || w->isX11OverrideRedirect() || w->hasPopupAt(pos))
        return std::nullopt;

    // The shell's bar, notifications and launcher stay clickable.
    const auto monitor = g_pCompositor->getMonitorFromVector(pos);
    if (!monitor)
        return std::nullopt;
    Vector2D surfaceCoords;
    PHLLS    layer;
    for (const auto l : {ZWLR_LAYER_SHELL_V1_LAYER_TOP, ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY}) {
        g_pCompositor->vectorToLayerSurface(pos, &monitor->m_layerSurfaceLayers[l], &surfaceCoords, &layer);
        if (layer)
            return std::nullopt;
    }

    const int  grab    = *PBORDERSIZE + *PBORDERGRABEXTEND;
    const CBox content = {w->m_realPosition->value(), w->m_realSize->value()};
    CBox       visible = content;
    visible.addExtents(w->getFullWindowReservedArea());
    CBox outer = visible;
    outer.expand(grab);

    // Below this line Hyprland's own border grab takes over (it surrounds the
    // content only), and the title bar itself drags the window.
    const double bottom = std::max(visible.y, content.y - grab);
    if (!outer.containsPoint(pos) || visible.containsPoint(pos) || pos.y >= bottom)
        return std::nullopt;

    // Corner zones as wide as Hyprland's corner cursor zones.
    const double corner = w->rounding() + w->getRealBorderSize() + 10;
    return STopEdges{w, pos.x < visible.x + corner, pos.x > visible.x + visible.w - corner};
}

static const char* topCursor(bool left, bool right) {
    return left ? "nw-resize" : right ? "ne-resize" : "n-resize";
}

static bool beginTopResize(const Vector2D& pos) {
    if (g_dragging || g_topResize || g_layoutManager->dragController()->target())
        return false;
    const auto edges = topEdgesAt(pos);
    if (!edges)
        return false;
    const auto w = edges->window;
    g_topResize  = STopResize{w, edges->left, edges->right, pos, w->layoutTarget()->position()};
    Desktop::focusState()->fullWindowFocus(w, Desktop::FOCUS_REASON_CLICK);
    g_pCompositor->changeWindowZOrder(w, true);
    Cursor::overrideController->setOverride(topCursor(edges->left, edges->right), Cursor::CURSOR_OVERRIDE_SPECIAL_ACTION);
    return true;
}

static void updateTopResize(const Vector2D& pos) {
    const auto w = g_topResize->window.lock();
    if (!validMapped(w) || !w->layoutTarget())
        return;
    const auto target = w->layoutTarget();
    const auto delta  = pos - g_topResize->beginMouse;
    const auto begin  = g_topResize->beginBox;
    const auto min    = target->minSize().value_or(Vector2D{MIN_WINDOW_SIZE, MIN_WINDOW_SIZE});
    const auto max    = target->maxSize().value_or(Math::VECTOR2D_MAX);

    CBox box = begin;
    box.h    = std::clamp(begin.h - delta.y, min.y, max.y);
    box.y    = begin.y + begin.h - box.h;
    if (g_topResize->left) {
        box.w = std::clamp(begin.w - delta.x, min.x, max.x);
        box.x = begin.x + begin.w - box.w;
    } else if (g_topResize->right)
        box.w = std::clamp(begin.w + delta.x, min.x, max.x);

    box.round();
    target->damageEntire();
    target->setPositionGlobal(box);
    target->warpPositionSize();
    target->damageEntire();
}

static void endTopResize() {
    if (!g_topResize)
        return;
    g_topResize.reset();
    Cursor::overrideController->unsetOverride(Cursor::CURSOR_OVERRIDE_SPECIAL_ACTION);
}

// The resize cursor over a top band. Hyprland's own border cursor stops at the
// content's grab area, so it never shows above a title bar. The lowest override
// group, so Hyprland's own border and drag cursors win.
static void updateTopCursor(const Vector2D& pos) {
    const auto edges = g_buttonsHeld ? std::nullopt : topEdgesAt(pos);
    if (edges)
        Cursor::overrideController->setOverride(topCursor(edges->left, edges->right), Cursor::CURSOR_OVERRIDE_UNKNOWN);
    else
        Cursor::overrideController->unsetOverride(Cursor::CURSOR_OVERRIDE_UNKNOWN);
}

// --- Edge snapping ---------------------------------------------------------

// How close to a screen edge the pointer must come to offer a snap.
constexpr double SNAP_EDGE = 4;

static std::string g_snapZone;  // "", "left", "right" or "maximize"
static std::string g_snapEvent; // the last "facetsnap" data sent

static bool anyMonitorAt(const Vector2D& pos) {
    return std::ranges::any_of(g_pCompositor->m_monitors, [&](const auto& m) { return CBox{m->m_position, m->m_size}.containsPoint(pos); });
}

static PHLWINDOW movingWindow() {
    const auto& drag  = g_layoutManager->dragController();
    const auto target = drag->target();
    if (!target || drag->mode() != MBIND_MOVE || !target->floating())
        return nullptr;
    const auto w = target->window();
    return validMapped(w) ? w : nullptr;
}

static void announceSnap(const std::string& data) {
    if (data == g_snapEvent)
        return;
    g_snapEvent = data;
    g_pEventManager->postEvent(SHyprIPCEvent{"facetsnap", data});
}

static void updateSnap(const Vector2D& pos) {
    std::string zone;
    PHLMONITOR  monitor;
    if (movingWindow() && (monitor = g_pCompositor->getMonitorFromVector(pos))) {
        const CBox m = {monitor->m_position, monitor->m_size};
        // Only an outer edge, where the pointer stops; not one shared with
        // another monitor.
        if (pos.y < m.y + SNAP_EDGE && !anyMonitorAt({pos.x, m.y - 1}))
            zone = "maximize";
        else if (pos.x < m.x + SNAP_EDGE && !anyMonitorAt({m.x - 1, pos.y}))
            zone = "left";
        else if (pos.x >= m.x + m.w - SNAP_EDGE && !anyMonitorAt({m.x + m.w, pos.y}))
            zone = "right";
    }
    g_snapZone = zone;
    announceSnap(zone.empty() ? "none" : zone + "," + monitor->m_name);
}

// On release: snap the dragged window to the zone it was dropped in, once the
// drag has ended.
static void dropSnap() {
    const auto w    = movingWindow();
    const auto zone = g_snapZone;
    g_snapZone.clear();
    announceSnap("none");
    if (!w || zone.empty())
        return;
    g_pEventLoopManager->doLater([weak = PHLWINDOWREF{w}, zone] {
        const auto w = weak.lock();
        if (!validMapped(w))
            return;
        if (Desktop::focusState()->window() != w)
            Desktop::focusState()->fullWindowFocus(w, Desktop::FOCUS_REASON_DESKTOP_STATE_CHANGE);
        const auto result = HyprlandAPI::invokeHyprctlCommand("eval", std::format("facet.snap(\"{}\")", zone));
        Log::logger->log(Log::DEBUG, "[facet-csd] snap {} -> {}", zone, result);
    });
}

// --- Unmaximize on drag ----------------------------------------------------

// Where a press landed on a maximized window, relative to its own area.
struct SMaximizedPress {
    PHLWINDOWREF window;
    double       fx, oy, fy; // fraction of the width, offset and fraction down
};
static std::optional<SMaximizedPress> g_maximizedPress;

static void recordMaximizedPress(const Vector2D& pos) {
    g_maximizedPress.reset();
    const auto w = g_pCompositor->vectorToWindowUnified(pos, Desktop::View::ALLOW_FLOATING | Desktop::View::RESERVED_EXTENTS | Desktop::View::INPUT_EXTENTS);
    if (!w || w->m_fullscreenState.internal != FSMODE_MAXIMIZED)
        return;
    const CBox box = {w->m_realPosition->value(), w->m_realSize->value()};
    if (box.w < 1 || box.h < 1)
        return;
    g_maximizedPress = SMaximizedPress{w, (pos.x - box.x) / box.w, pos.y - box.y, (pos.y - box.y) / box.h};
}

// Called when a window leaves fullscreen or maximize. If a drag just did that
// to the window pressed, move it so the grabbed spot is under the pointer.
// Hyprland's drag keeps its start position privately, so the drag is restarted
// from the new place rather than adjusted.
static void regrabUnmaximized(PHLWINDOW window) {
    if (!g_maximizedPress || g_maximizedPress->window.lock() != window || !g_buttonsHeld || window->isFullscreen())
        return;
    const auto press = *g_maximizedPress;
    g_maximizedPress.reset();
    // After the drag has finished placing the window itself.
    g_pEventLoopManager->doLater([weak = PHLWINDOWREF{window}, press] {
        const auto  w    = weak.lock();
        const auto& drag = g_layoutManager->dragController();
        if (!validMapped(w) || w->isFullscreen() || !w->layoutTarget() || drag->mode() != MBIND_MOVE || !drag->target() || drag->target()->window() != w)
            return;
        const auto   target = w->layoutTarget();
        const auto   size   = target->position().size();
        const auto   mouse  = g_pInputManager->getMouseCoordsInternal();
        const double oy     = press.oy < size.y / 2 ? press.oy : press.fy * size.y;
        CBox         box    = {mouse.x - press.fx * size.x, mouse.y - oy, size.x, size.y};
        box.round();
        CKeybindManager::changeMouseBindMode(MBIND_INVALID);
        target->setPositionGlobal(box);
        target->warpPositionSize();
        CKeybindManager::changeMouseBindMode(MBIND_MOVE);
    });
}

// Puts the other windows on a fullscreen or maximized window's workspace back
// under it, as Hyprland does when the window first becomes fullscreen.
static void lowerBelowFullscreen(PHLWINDOW window) {
    if (!window || !window->isFullscreen() || !window->m_workspace)
        return;

    for (auto& w : g_pCompositor->m_windows) {
        if (w == window || w->m_workspace != window->m_workspace || w->m_fadingOut || w->m_pinned || !w->m_createdOverFullscreen)
            continue;
        w->m_createdOverFullscreen = false;
        w->updateFullscreenInputState();
        *w->alpha(Desktop::View::WINDOW_ALPHA_FULLSCREEN) = w->isBlockedByFullscreen() ? 0.F : 1.F;
        g_pHyprRenderer->damageWindow(w);
    }
}

static void unhookWindow(PHLWINDOW window) {
    const auto resource = toplevelResource(window);
    if (!resource)
        return;

    resource->setMove(nullptr);
    resource->setResize(nullptr);
    resource->setSetMinimized(nullptr);
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    // Both return C strings; compare their contents, not their addresses.
    if (std::string{__hyprland_api_get_hash()} != std::string{__hyprland_api_get_client_hash()}) {
        HyprlandAPI::addNotification(PHANDLE, "[facet-csd] Not loaded: built for a different Hyprland version", CHyprColor{1.0, 0.2, 0.2, 1.0}, 5000);
        throw std::runtime_error("[facet-csd] version mismatch");
    }

    static auto onOpen = Event::bus()->m_events.window.open.listen([](PHLWINDOW window) { hookWindow(window); });

    static auto onFullscreen = Event::bus()->m_events.window.fullscreen.listen([](PHLWINDOW window) { regrabUnmaximized(window); });

    static auto onActive = Event::bus()->m_events.window.active.listen([](PHLWINDOW window, Desktop::eFocusReason) { lowerBelowFullscreen(window); });

    // This listener is registered before hyprbars' (one per title bar, added as
    // windows open), so it sees a press first and can claim it.
    static auto onButton = Event::bus()->m_events.input.mouse.button.listen([](IPointer::SButtonEvent event, Event::SCallbackInfo& info) {
        if (event.state == WL_POINTER_BUTTON_STATE_PRESSED) {
            g_buttonsHeld++;
            if (g_buttonsHeld == 1 && event.button == BTN_LEFT) {
                const auto pos = g_pInputManager->getMouseCoordsInternal();
                recordMaximizedPress(pos);
                if (beginTopResize(pos))
                    info.cancelled = true;
            }
            return;
        }
        g_buttonsHeld = std::max(0, g_buttonsHeld - 1);
        g_maximizedPress.reset();
        if (g_topResize) {
            endTopResize();
            info.cancelled = true;
            return;
        }
        dropSnap();
        endDrag();
    });

    static auto onMove = Event::bus()->m_events.input.mouse.move.listen([](Vector2D pos, Event::SCallbackInfo&) {
        if (g_topResize)
            updateTopResize(pos);
        updateTopCursor(pos);
        updateSnap(pos);
    });

    for (auto& window : g_pCompositor->m_windows)
        hookWindow(window);

    return {"facet-csd", "Move, resize and minimize windows from client-side title bars.", "facet", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    endDrag();
    endTopResize();
    Cursor::overrideController->unsetOverride(Cursor::CURSOR_OVERRIDE_UNKNOWN);
    announceSnap("none");
    // The handlers point into this plugin's code, which is about to be unloaded.
    for (auto& window : g_pCompositor->m_windows)
        unhookWindow(window);
}

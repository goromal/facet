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

#define WLR_USE_UNSTABLE

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/Window.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/managers/KeybindManager.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>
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

    static auto onActive = Event::bus()->m_events.window.active.listen([](PHLWINDOW window, Desktop::eFocusReason) { lowerBelowFullscreen(window); });

    static auto onButton = Event::bus()->m_events.input.mouse.button.listen([](IPointer::SButtonEvent event, Event::SCallbackInfo&) {
        if (event.state == WL_POINTER_BUTTON_STATE_PRESSED) {
            g_buttonsHeld++;
            return;
        }
        g_buttonsHeld = std::max(0, g_buttonsHeld - 1);
        endDrag();
    });

    for (auto& window : g_pCompositor->m_windows)
        hookWindow(window);

    return {"facet-csd", "Move, resize and minimize windows from client-side title bars.", "facet", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    endDrag();
    // The handlers point into this plugin's code, which is about to be unloaded.
    for (auto& window : g_pCompositor->m_windows)
        unhookWindow(window);
}

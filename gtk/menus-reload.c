/* facet: makes running GTK apps follow `facet theme`.
 *
 * GTK reads the user CSS, and with it facet's menu colors, only when an app starts.
 * This watches facet's generated menu CSS and reapplies it whenever it is rewritten.
 * It is built twice, from this one file:
 *   - for GTK 3, as a module that apps load because the session sets GTK3_MODULES;
 *   - for GTK 4, which has no modules, as a Files (Nautilus) extension.
 * Without the CSS file (outside a Facet session) it adds no styling.
 */
#include <gtk/gtk.h>
#include <gmodule.h>

/* Above the user CSS, whose copy of the colors is the one read at startup. */
#define PRIORITY (GTK_STYLE_PROVIDER_PRIORITY_USER + 1)

static GtkCssProvider *provider;
static GFileMonitor *monitor;

static void load(GFile *file)
{
    char *css = NULL;

    if (!g_file_load_contents(file, NULL, &css, NULL, NULL, NULL))
        css = g_strdup("");
#if GTK_MAJOR_VERSION >= 4
    gtk_css_provider_load_from_string(provider, css);
#else
    gtk_css_provider_load_from_data(provider, css, -1, NULL);
#endif
    g_free(css);
}

static void changed(GFileMonitor *m, GFile *file, GFile *other, GFileMonitorEvent event, gpointer data)
{
    load(data);
}

/* Runs once the main loop does, by when the display is open. */
static gboolean start(gpointer data)
{
    char *path;
    GFile *file;
#if GTK_MAJOR_VERSION >= 4
    GdkDisplay *target = gdk_display_get_default();
#else
    GdkScreen *target = gdk_screen_get_default();
#endif

    if (!target || provider)
        return G_SOURCE_REMOVE;

    path = g_strdup_printf("%s/facet/gtk%d-menus.css", g_get_user_state_dir(), GTK_MAJOR_VERSION);
    file = g_file_new_for_path(path);
    g_free(path);

    provider = gtk_css_provider_new();
    load(file);
#if GTK_MAJOR_VERSION >= 4
    gtk_style_context_add_provider_for_display(target, GTK_STYLE_PROVIDER(provider), PRIORITY);
#else
    gtk_style_context_add_provider_for_screen(target, GTK_STYLE_PROVIDER(provider), PRIORITY);
#endif

    monitor = g_file_monitor_file(file, G_FILE_MONITOR_NONE, NULL, NULL);
    if (monitor)
        g_signal_connect_data(monitor, "changed", G_CALLBACK(changed), file, (GClosureNotify)g_object_unref, 0);
    else
        g_object_unref(file);
    return G_SOURCE_REMOVE;
}

#if GTK_MAJOR_VERSION >= 4
/* The Nautilus extension interface; this extension offers no types of its own. */
G_MODULE_EXPORT void nautilus_module_initialize(GTypeModule *module)
{
    g_idle_add(start, NULL);
}

G_MODULE_EXPORT void nautilus_module_shutdown(void) {}

G_MODULE_EXPORT void nautilus_module_list_types(const GType **types, int *count)
{
    *types = NULL;
    *count = 0;
}
#else
G_MODULE_EXPORT void gtk_module_init(int *argc, char ***argv)
{
    g_idle_add(start, NULL);
}
#endif

/* The idle and file callbacks must outlive any unloading of the module. */
G_MODULE_EXPORT const char *g_module_check_init(GModule *module)
{
    g_module_make_resident(module);
    return NULL;
}

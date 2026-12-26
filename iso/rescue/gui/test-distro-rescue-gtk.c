/* The window with fake commands: every card starts its own tool, once; the
 * other language asks first, "no" changes nothing, "yes" runs the change.
 * The texts seen go to the file $TEXTS, one per line. */
#define TESTING
#include "distro-rescue-gtk.c"

static GString *texts;
static GPtrArray *cards, *buttons;

static void walk(GtkWidget *w, gpointer data)
{
    if (GTK_IS_LABEL(w) && *gtk_label_get_text(GTK_LABEL(w)))
        g_string_append_printf(texts, "%s\n", gtk_label_get_text(GTK_LABEL(w)));
    if (g_object_get_data(G_OBJECT(w), "id"))
        g_ptr_array_add(cards, w);
    else if (GTK_IS_BUTTON(w))
        g_ptr_array_add(buttons, w);
    if (GTK_IS_CONTAINER(w))
        gtk_container_forall(GTK_CONTAINER(w), walk, data);
}

static void wait_ms(int ms)
{
    for (gint64 end = g_get_monotonic_time() + ms * 1000; g_get_monotonic_time() < end; g_usleep(5000))
        while (gtk_events_pending())
            gtk_main_iteration();
}

static char *log_now(void)
{
    char *content = NULL;
    wait_ms(150);
    if (!g_file_get_contents(g_getenv("CALLS"), &content, NULL, NULL))
        content = g_strdup("");
    g_file_set_contents(g_getenv("CALLS"), "", 0, NULL);
    return content;
}

static GtkWidget *button(const char *label)
{
    for (guint i = 0; i < buttons->len; i++)
        if (!g_strcmp0(gtk_button_get_label(buttons->pdata[i]), label))
            return buttons->pdata[i];
    g_error("no button \"%s\"", label);
}

int main(int argc, char **argv)
{
    gtk_init(&argc, &argv);
    texts = g_string_new(NULL);
    cards = g_ptr_array_new();
    buttons = g_ptr_array_new();
    build();
    wait_ms(300);
    walk(window, NULL);
    g_file_set_contents(g_getenv("TEXTS"), texts->str, -1, NULL);
    if (cards->len != (guint)atoi(g_getenv("TOOLS")))
        g_error("%u cards, not %s", cards->len, g_getenv("TOOLS"));
    g_free(log_now());
    for (guint i = 0; i < cards->len; i++) {
        g_autofree char *want = g_strdup_printf("rescue --window %s\n", (char *)g_object_get_data(cards->pdata[i], "id"));
        gtk_button_clicked(cards->pdata[i]);
        g_autofree char *got = log_now();
        if (strcmp(want, got))
            g_error("a card started \"%s\", not \"%s\"", got, want);
    }
    gboolean it = italian();
    GtkWidget *other = it ? en_button : it_button, *mine = it ? it_button : en_button;
    if (!gtk_toggle_button_get_active(GTK_TOGGLE_BUTTON(mine)))
        g_error("the language of now is not the one marked");
    gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(other), TRUE);
    if (!gtk_revealer_get_reveal_child(GTK_REVEALER(question)))
        g_error("the other language does not ask");
    gtk_button_clicked(GTK_BUTTON(button(it ? "Cancel" : "Annulla")));
    g_autofree char *none = log_now();
    if (*none || gtk_revealer_get_reveal_child(GTK_REVEALER(question)) || !gtk_toggle_button_get_active(GTK_TOGGLE_BUTTON(mine)))
        g_error("\"no\" changed something: %s", none);
    gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(other), TRUE);
    gtk_button_clicked(GTK_BUTTON(button(it ? "Switch to English" : "Passa all'italiano")));
    g_autofree char *yes = log_now();
    if (strcmp(yes, it ? "language en\n" : "language it\n"))
        g_error("\"yes\" ran \"%s\"", yes);
    g_print("ok: %u cards, language %s\n", cards->len, it ? "it" : "en");
    return 0;
}

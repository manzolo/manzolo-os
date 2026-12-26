/* distro-rescue-gtk: the window of the rescue menu.
 *
 * It reads tools.tsv, as the text menu does, and shows a card for each tool:
 * a click starts "distro-rescue --window ID", which knows how. It runs
 * nothing itself. The two languages are at the top: the other one starts the
 * desktop again (distro-language), after a question.
 *
 * DISTRO_RESCUE_SHARE, DISTRO_RESCUE and DISTRO_LANGUAGE put other files and
 * commands in the place of the real ones, for the tests.
 */
#include <gtk/gtk.h>
#include <stdlib.h>
#include <string.h>

enum { ID, SECTION, HOW, ICON, NAME_EN, NAME_IT, ABOUT_EN, ABOUT_IT, COMMAND, FIELDS };

static GtkWidget *window, *question, *question_text, *status, *it_button, *en_button;

static gboolean italian(void)
{
    const char *l = g_getenv("LANG");
    return l && g_str_has_prefix(l, "it");
}
#define T(en, it) (italian() ? (it) : (en))

static const char *section_name(const char *id)
{
    static const char *names[][3] = {
        { "system", "Installed systems", "Sistemi installati" },
        { "disks", "Disks", "Dischi" },
        { "files", "Files and network shares", "File e condivisioni" },
        { "windows", "Windows", "Windows" },
        { "virtual", "Virtual machines and USB sticks", "Macchine virtuali e chiavette" },
        { "computer", "The computer", "Il computer" },
    };
    for (guint i = 0; i < G_N_ELEMENTS(names); i++)
        if (!strcmp(names[i][0], id))
            return T(names[i][1], names[i][2]);
    return id;
}

/* The accent is that of the theme: orange or indigo, as the distro is. */
static const char *style =
    ".rescue-title { font-size: 22pt; font-weight: 800; }"
    ".rescue-section { color: @theme_selected_bg_color; font-weight: 700; }"
    "button.rescue-card { padding: 10px 12px; border-radius: 10px; box-shadow: none; text-shadow: none;"
    "  background-image: none; background-color: alpha(@theme_fg_color, 0.06);"
    "  border: 1px solid alpha(@theme_fg_color, 0.10); }"
    "button.rescue-card:hover { background-color: alpha(@theme_selected_bg_color, 0.18);"
    "  border-color: @theme_selected_bg_color; }"
    "button.rescue-card:focus { border-color: @theme_selected_bg_color; }"
    "button.rescue-card:active { background-color: alpha(@theme_selected_bg_color, 0.35); }"
    "button.rescue-language:checked { background-image: none; background-color: @theme_selected_bg_color;"
    "  color: @theme_selected_fg_color; text-shadow: none; }"
    ".rescue-icon { color: @theme_selected_bg_color; }"
    ".rescue-about { font-size: 90%; }";

static void add_class(GtkWidget *w, const char *name)
{
    gtk_style_context_add_class(gtk_widget_get_style_context(w), name);
}

static GtkWidget *text(const char *words, const char *class_name)
{
    GtkWidget *label = gtk_label_new(words);
    gtk_label_set_xalign(GTK_LABEL(label), 0);
    gtk_label_set_line_wrap(GTK_LABEL(label), TRUE);
    if (class_name)
        add_class(label, class_name);
    return label;
}

/* The line at the bottom: there only when it has something to say. */
static void tell(const char *words)
{
    gtk_label_set_text(GTK_LABEL(status), words);
    gtk_widget_show(status);
}

static gboolean run(const char *variable, const char *command, const char *argument)
{
    const char *other = g_getenv(variable);
    g_autofree char *line = g_strdup_printf("%s %s", other ? other : command, argument);
    g_autoptr(GError) error = NULL;
    if (g_spawn_command_line_async(line, &error))
        return TRUE;
    tell(error->message);
    return FALSE;
}

static gboolean forget_status(gpointer data)
{
    (void)data;
    gtk_widget_hide(status);
    return G_SOURCE_REMOVE;
}

static void on_card(GtkButton *card, gpointer data)
{
    (void)data;
    g_autofree char *argument = g_strdup_printf("--window %s", (char *)g_object_get_data(G_OBJECT(card), "id"));
    if (run("DISTRO_RESCUE", "/usr/local/bin/distro-rescue", argument)) {
        g_autofree char *words = g_strdup_printf(T("Opening: %s", "Apro: %s"),
                                                 (char *)g_object_get_data(G_OBJECT(card), "name"));
        tell(words);
        g_timeout_add_seconds(4, forget_status, NULL);
    }
}

static GtkWidget *card_new(char **row)
{
    const char *name = T(row[NAME_EN], row[NAME_IT]);
    GtkWidget *card = gtk_button_new(), *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
    GtkWidget *words = gtk_box_new(GTK_ORIENTATION_VERTICAL, 2);
    GtkWidget *icon = gtk_image_new_from_icon_name(row[ICON], GTK_ICON_SIZE_DND);
    gtk_image_set_pixel_size(GTK_IMAGE(icon), 28);
    add_class(icon, "rescue-icon");

    /* "Clone disks (tool)": the name of the program is there, but quieter */
    GtkWidget *title = text(NULL, NULL);
    const char *open = strrchr(name, '(');
    g_autofree char *head = g_strndup(name, open ? (gsize)(open - name) : strlen(name));
    g_autofree char *markup = g_markup_printf_escaped("<b>%s</b><span alpha='60%%'>%s</span>", g_strchomp(head), "");
    if (open) {
        g_autofree char *inside = g_strndup(open + 1, strlen(open) - 2);
        g_free(markup);
        markup = g_markup_printf_escaped("<b>%s</b>  <span size='small' alpha='60%%'>%s</span>", head, inside);
    }
    gtk_label_set_markup(GTK_LABEL(title), markup);
    GtkWidget *about = text(T(row[ABOUT_EN], row[ABOUT_IT]), "rescue-about");
    add_class(about, "dim-label");
    gtk_label_set_width_chars(GTK_LABEL(about), 24);
    gtk_label_set_max_width_chars(GTK_LABEL(about), 34);
    gtk_label_set_max_width_chars(GTK_LABEL(title), 34);

    gtk_box_pack_start(GTK_BOX(words), title, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(words), about, FALSE, FALSE, 0);
    gtk_widget_set_valign(words, GTK_ALIGN_CENTER);
    gtk_box_pack_start(GTK_BOX(box), icon, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(box), words, TRUE, TRUE, 0);
    gtk_container_add(GTK_CONTAINER(card), box);
    add_class(card, "rescue-card");
    g_object_set_data_full(G_OBJECT(card), "id", g_strdup(row[ID]), g_free);
    g_object_set_data_full(G_OBJECT(card), "name", g_strdup(name), g_free);
    g_signal_connect(card, "clicked", G_CALLBACK(on_card), NULL);
    return card;
}

/* Cards by section; how many there are, or -1 if the table cannot be read. */
static int load_tools(GtkWidget *page)
{
    const char *share = g_getenv("DISTRO_RESCUE_SHARE");
    g_autofree char *path = g_build_filename(share ? share : "/usr/share/distro/rescue", "tools.tsv", NULL);
    g_autofree char *content = NULL;
    if (!g_file_get_contents(path, &content, NULL, NULL))
        return -1;
    g_auto(GStrv) lines = g_strsplit(content, "\n", -1);
    g_autofree char *section = NULL;
    GtkWidget *flow = NULL;
    int count = 0;
    for (char **line = lines; *line; line++) {
        if (!**line || **line == '#')
            continue;
        g_auto(GStrv) row = g_strsplit(*line, "\t", FIELDS);
        if (g_strv_length(row) != FIELDS)
            return -1;
        if (g_strcmp0(section, row[SECTION])) {
            g_free(section);
            section = g_strdup(row[SECTION]);
            GtkWidget *title = text(section_name(section), "rescue-section");
            gtk_widget_set_margin_top(title, 10);
            gtk_box_pack_start(GTK_BOX(page), title, FALSE, FALSE, 0);
            flow = gtk_flow_box_new();
            gtk_flow_box_set_selection_mode(GTK_FLOW_BOX(flow), GTK_SELECTION_NONE);
            gtk_flow_box_set_homogeneous(GTK_FLOW_BOX(flow), TRUE);
            gtk_flow_box_set_min_children_per_line(GTK_FLOW_BOX(flow), 1);
            gtk_flow_box_set_max_children_per_line(GTK_FLOW_BOX(flow), 3);
            gtk_flow_box_set_column_spacing(GTK_FLOW_BOX(flow), 8);
            gtk_flow_box_set_row_spacing(GTK_FLOW_BOX(flow), 8);
            gtk_box_pack_start(GTK_BOX(page), flow, FALSE, FALSE, 0);
        }
        GtkWidget *card = card_new(row);
        gtk_container_add(GTK_CONTAINER(flow), card);
        /* the card takes the keyboard, not the cell around it */
        gtk_widget_set_can_focus(gtk_widget_get_parent(card), FALSE);
        count++;
    }
    return count;
}

/* ---- the language ------------------------------------------------------- */

static void show_language(void)
{
    gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(italian() ? it_button : en_button), TRUE);
}

static void on_language(GtkToggleButton *button, gpointer data)
{
    (void)data;
    if (!gtk_toggle_button_get_active(button))
        return;
    gboolean other = (GTK_WIDGET(button) == it_button) != italian();
    gtk_revealer_set_reveal_child(GTK_REVEALER(question), other);
}

static void on_language_yes(void)
{
    if (run("DISTRO_LANGUAGE", "sudo -n /usr/local/sbin/distro-language", italian() ? "en" : "it"))
        gtk_widget_set_sensitive(window, FALSE);
}

static GtkWidget *language_question(void)
{
    /* in the language it changes to, for who cannot read this one */
    GtkWidget *bar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
    question_text = text(italian()
        ? "English: the desktop starts again. The open windows are closed, the disks stay as they are."
        : "Italiano: la scrivania riparte. Le finestre aperte si chiudono, i dischi restano come sono.", NULL);
    GtkWidget *no = gtk_button_new_with_label(italian() ? "Cancel" : "Annulla");
    GtkWidget *yes = gtk_button_new_with_label(italian() ? "Switch to English" : "Passa all'italiano");
    add_class(yes, "suggested-action");
    gtk_widget_set_valign(no, GTK_ALIGN_CENTER);
    gtk_widget_set_valign(yes, GTK_ALIGN_CENTER);
    g_signal_connect(no, "clicked", G_CALLBACK(show_language), NULL);
    g_signal_connect(yes, "clicked", G_CALLBACK(on_language_yes), NULL);
    gtk_container_set_border_width(GTK_CONTAINER(bar), 12);
    gtk_box_pack_start(GTK_BOX(bar), question_text, TRUE, TRUE, 0);
    gtk_box_pack_start(GTK_BOX(bar), no, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(bar), yes, FALSE, FALSE, 0);
    question = gtk_revealer_new();
    gtk_container_add(GTK_CONTAINER(question), bar);
    return question;
}

/* ---- the window --------------------------------------------------------- */

static gboolean on_key(GtkWidget *w, GdkEventKey *event, gpointer data)
{
    (void)data;
    if (event->keyval != GDK_KEY_Escape)
        return FALSE;
    gtk_widget_destroy(w);
    return TRUE;
}

static void build(void)
{
    g_autoptr(GtkCssProvider) css = gtk_css_provider_new();
    gtk_css_provider_load_from_data(css, style, -1, NULL);
    gtk_style_context_add_provider_for_screen(gdk_screen_get_default(), GTK_STYLE_PROVIDER(css),
                                              GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);

    window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    gtk_window_set_default_size(GTK_WINDOW(window), 980, 660);
    gtk_window_set_position(GTK_WINDOW(window), GTK_WIN_POS_CENTER);
    gtk_window_set_icon_name(GTK_WINDOW(window), "distro-rescue");
    g_signal_connect(window, "key-press-event", G_CALLBACK(on_key), NULL);

    GtkWidget *header = gtk_header_bar_new();
    gtk_header_bar_set_title(GTK_HEADER_BAR(header), T("Rescue", "Soccorso"));
    gtk_header_bar_set_show_close_button(GTK_HEADER_BAR(header), TRUE);
    GtkWidget *languages = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    add_class(languages, "linked");
    it_button = gtk_radio_button_new_with_label(NULL, "Italiano");
    en_button = gtk_radio_button_new_with_label_from_widget(GTK_RADIO_BUTTON(it_button), "English");
    gtk_toggle_button_set_mode(GTK_TOGGLE_BUTTON(it_button), FALSE);
    gtk_toggle_button_set_mode(GTK_TOGGLE_BUTTON(en_button), FALSE);
    add_class(it_button, "rescue-language");
    add_class(en_button, "rescue-language");
    gtk_box_pack_start(GTK_BOX(languages), it_button, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(languages), en_button, FALSE, FALSE, 0);
    gtk_header_bar_pack_start(GTK_HEADER_BAR(header), languages);
    gtk_window_set_titlebar(GTK_WINDOW(window), header);

    GtkWidget *all = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
    gtk_box_pack_start(GTK_BOX(all), language_question(), FALSE, FALSE, 0);
    show_language();
    g_signal_connect(it_button, "toggled", G_CALLBACK(on_language), NULL);
    g_signal_connect(en_button, "toggled", G_CALLBACK(on_language), NULL);

    GtkWidget *page = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6);
    gtk_container_set_border_width(GTK_CONTAINER(page), 20);
    GtkWidget *top = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 16);
    GtkWidget *ring = gtk_image_new_from_icon_name("distro-rescue", GTK_ICON_SIZE_DIALOG);
    gtk_image_set_pixel_size(GTK_IMAGE(ring), 64);
    GtkWidget *words = gtk_box_new(GTK_ORIENTATION_VERTICAL, 2);
    gtk_widget_set_valign(words, GTK_ALIGN_CENTER);
    gtk_box_pack_start(GTK_BOX(words), text(T("What happened to this PC?", "Cosa è successo a questo PC?"),
                                            "rescue-title"), FALSE, FALSE, 0);
    GtkWidget *calm = text(T("The disks of this PC are not touched until you choose to.",
                             "I dischi di questo PC non si toccano finché non lo scegli tu."), "dim-label");
    gtk_box_pack_start(GTK_BOX(words), calm, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(top), ring, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(top), words, TRUE, TRUE, 0);
    gtk_box_pack_start(GTK_BOX(page), top, FALSE, FALSE, 0);

    status = text("", "dim-label");
    gtk_widget_set_no_show_all(status, TRUE);
    if (load_tools(page) < 1)
        tell(T("The list of the tools cannot be read.",
                                                "L'elenco degli strumenti non si legge."));
    GtkWidget *scroll = gtk_scrolled_window_new(NULL, NULL);
    gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(scroll), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_scrolled_window_set_overlay_scrolling(GTK_SCROLLED_WINDOW(scroll), FALSE);
    gtk_container_add(GTK_CONTAINER(scroll), page);
    gtk_box_pack_start(GTK_BOX(all), scroll, TRUE, TRUE, 0);
    gtk_widget_set_margin_start(status, 20);
    gtk_widget_set_margin_top(status, 6);
    gtk_widget_set_margin_bottom(status, 6);
    gtk_box_pack_start(GTK_BOX(all), status, FALSE, FALSE, 0);
    gtk_container_add(GTK_CONTAINER(window), all);
    gtk_widget_show_all(window);
}

#ifndef TESTING
int main(int argc, char **argv)
{
    g_set_prgname("distro-rescue");
    if (!gtk_init_check(&argc, &argv))
        return 1;    /* no screen: distro-rescue goes on with the text menu */
    build();
    g_signal_connect(window, "destroy", G_CALLBACK(gtk_main_quit), NULL);
    gtk_main();
    return 0;
}
#endif

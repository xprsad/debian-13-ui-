#!/usr/bin/env python3
import glob
import os
import subprocess
import urllib.parse
import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk


def load_apps():
    apps = []
    for path in glob.glob("/usr/share/applications/*.desktop") + glob.glob(
        os.path.expanduser("~/.local/share/applications/*.desktop")
    ):
        name, exec_cmd, nodisp = None, None, False
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                in_entry = False
                for line in f:
                    s = line.strip()
                    if s == "[Desktop Entry]":
                        in_entry = True
                        continue
                    if s.startswith("[") and in_entry:
                        break
                    if not in_entry:
                        continue
                    if s.startswith("NoDisplay=true"):
                        nodisp = True
                    elif s.startswith("Name=") and not name:
                        name = s.split("=", 1)[1]
                    elif s.startswith("Exec=") and not exec_cmd:
                        raw = s.split("=", 1)[1]
                        exec_cmd = " ".join(
                            p for p in raw.split() if not p.startswith("%")
                        )
            if name and exec_cmd and not nodisp:
                apps.append((name, exec_cmd))
        except OSError:
            pass
    apps.sort(key=lambda x: x[0].lower())
    return apps


class GlassSearch(Gtk.Window):
    def __init__(self):
        super().__init__(type=Gtk.WindowType.TOPLEVEL)
        self.set_decorated(False)
        self.set_skip_taskbar_hint(True)
        self.set_keep_above(True)
        self.set_default_size(520, 48)

        screen = self.get_screen()
        visual = screen.get_rgba_visual()
        if visual:
            self.set_visual(visual)
        self.set_app_paintable(True)

        mon = Gdk.Display.get_default().get_primary_monitor() or Gdk.Display.get_default().get_monitor(0)
        geo = mon.get_geometry()
        self.move(geo.x + (geo.width - 520) // 2, geo.y + 44)

        css = Gtk.CssProvider()
        css.load_from_data(b"""
            window {
                background-color: rgba(12, 12, 18, 0.72);
                border: 1px solid rgba(255, 255, 255, 0.16);
                border-radius: 14px;
            }
            entry {
                background: transparent;
                color: #f4f4f5;
                border: none;
                box-shadow: none;
                font-size: 15px;
                padding: 10px 14px;
                caret-color: #ff1e2d;
            }
            listbox {
                background: transparent;
            }
            listbox row {
                padding: 8px 14px;
                color: #e4e4e7;
                border-radius: 8px;
            }
            listbox row:selected {
                background-color: rgba(255, 30, 45, 0.28);
                color: #ffffff;
            }
        """)
        Gtk.StyleContext.add_provider_for_screen(
            screen, css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        self.apps = load_apps()
        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        vbox.set_margin_top(6)
        vbox.set_margin_bottom(6)
        vbox.set_margin_start(8)
        vbox.set_margin_end(8)
        self.add(vbox)

        self.entry = Gtk.Entry()
        self.entry.set_placeholder_text("Search apps or press Enter to search web...")
        self.entry.connect("changed", self.on_changed)
        self.entry.connect("activate", self.on_activate)
        vbox.pack_start(self.entry, False, False, 0)

        self.listbox = Gtk.ListBox()
        self.listbox.connect("row-activated", self.on_row_activated)
        vbox.pack_start(self.listbox, True, True, 0)

        self.connect("key-press-event", self.on_key)
        self.connect("focus-out-event", lambda *_: Gtk.main_quit())
        self.show_all()
        self.listbox.hide()

    def on_key(self, _, event):
        if event.keyval == Gdk.KEY_Escape:
            Gtk.main_quit()
        elif event.keyval == Gdk.KEY_Down and self.listbox.get_visible():
            self.listbox.grab_focus()
            first = self.listbox.get_row_at_index(0)
            if first:
                self.listbox.select_row(first)

    def on_changed(self, entry):
        q = entry.get_text().strip().lower()
        for child in self.listbox.get_children():
            self.listbox.remove(child)
        if not q:
            self.listbox.hide()
            self.resize(520, 48)
            return
        matches = [(n, c) for n, c in self.apps if q in n.lower()][:6]
        for name, cmd in matches:
            row = Gtk.ListBoxRow()
            row.cmd = cmd
            lbl = Gtk.Label(label=name, xalign=0)
            row.add(lbl)
            self.listbox.add(row)
        # Web search fallback row
        web_row = Gtk.ListBoxRow()
        web_row.cmd = f'firefox "https://www.google.com/search?q={urllib.parse.quote(entry.get_text().strip())}"'
        web_lbl = Gtk.Label(label=f'Search Web: "{entry.get_text().strip()}"', xalign=0)
        web_row.add(web_lbl)
        self.listbox.add(web_row)
        self.listbox.show_all()
        first = self.listbox.get_row_at_index(0)
        if first:
            self.listbox.select_row(first)

    def launch(self, cmd):
        subprocess.Popen(cmd, shell=True, start_new_session=True)
        Gtk.main_quit()

    def on_activate(self, _):
        row = self.listbox.get_selected_row() or self.listbox.get_row_at_index(0)
        if row and hasattr(row, "cmd"):
            self.launch(row.cmd)
        else:
            q = self.entry.get_text().strip()
            if q:
                self.launch(f'firefox "https://www.google.com/search?q={urllib.parse.quote(q)}"')

    def on_row_activated(self, _, row):
        if hasattr(row, "cmd"):
            self.launch(row.cmd)


if __name__ == "__main__":
    GlassSearch()
    Gtk.main()

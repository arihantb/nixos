# Calendar popup for the minimal desktop's bar (click the clock).
# A plain month view in a small floating window in the middle of the screen.
#
#   PageUp / PageDown        previous / next month
#   Shift+PageUp / PageDown  previous / next year
#   Home or t                back to today
#   Escape or q              close (so does clicking the clock again)
import datetime
import os
import signal
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib, Gtk  # noqa: E402

# Clicking the clock again closes the open calendar instead of opening a second.
PIDFILE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "minimal-calendar.pid")
try:
    with open(PIDFILE) as f:
        pid = int(f.read().strip())
    os.kill(pid, signal.SIGTERM)
    sys.exit(0)
except (OSError, ValueError):
    pass
with open(PIDFILE, "w") as f:
    f.write(str(os.getpid()))

CSS = b"""
* {
  font-family: "Maple Mono NF";
  font-size: 14px;
}
window {
  background: #000000;
  color: #cccccc;
  border: 1px solid #cccccc;
}
calendar {
  background: #000000;
  color: #cccccc;
  border: none;
  padding: 8px;
}
calendar.header {
  border: none;
  background: #000000;
}
calendar.button {
  color: #cccccc;
  background: transparent;
  box-shadow: none;
  transition: none;
}
calendar.button:hover { color: #ffffff; }
calendar.highlight { color: #707070; }
calendar:indeterminate { color: #444444; }
calendar:selected {
  background: #cccccc;
  color: #000000;
  border-radius: 0;
}
"""

GLib.set_prgname("calendar")  # Wayland app id, matched by the window rules


def cleanup(*_):
    try:
        os.remove(PIDFILE)
    except OSError:
        pass
    Gtk.main_quit()


signal.signal(signal.SIGTERM, lambda *_: GLib.idle_add(cleanup))

provider = Gtk.CssProvider()
provider.load_from_data(CSS)
Gtk.StyleContext.add_provider_for_screen(
    Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_USER
)

win = Gtk.Window(title="Calendar")
win.set_resizable(False)
win.set_decorated(False)
cal = Gtk.Calendar()
cal.set_display_options(
    Gtk.CalendarDisplayOptions.SHOW_HEADING | Gtk.CalendarDisplayOptions.SHOW_DAY_NAMES
)
win.add(cal)


def mark_today(*_):
    today = datetime.date.today()
    cal.clear_marks()
    year, month, _day = cal.get_date()  # month is 0-based
    if (year, month + 1) == (today.year, today.month):
        cal.mark_day(today.day)


def go_today():
    today = datetime.date.today()
    cal.select_month(today.month - 1, today.year)
    cal.select_day(today.day)


def shift(months):
    year, month, day = cal.get_date()
    total = year * 12 + month + months
    year, month = divmod(total, 12)
    cal.select_day(1)  # avoid an invalid day (e.g. 31 Feb) while switching
    cal.select_month(month, year)


def on_key(_w, ev):
    key = ev.keyval
    shift_held = ev.state & Gdk.ModifierType.SHIFT_MASK
    if key in (Gdk.KEY_Escape, Gdk.KEY_q):
        cleanup()
    elif key == Gdk.KEY_Page_Up:
        shift(-12 if shift_held else -1)
    elif key == Gdk.KEY_Page_Down:
        shift(12 if shift_held else 1)
    elif key in (Gdk.KEY_Home, Gdk.KEY_t):
        go_today()
    else:
        return False
    return True


cal.connect("month-changed", mark_today)
win.connect("key-press-event", on_key)
win.connect("destroy", cleanup)
mark_today()
win.show_all()
Gtk.main()

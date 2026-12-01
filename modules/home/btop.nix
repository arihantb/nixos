{ ... }:
{
  programs.btop = {
    enable = true;
    settings = {
      color_theme = "TTY";
      theme_background = false;
      update_ms = 1000;
      rounded_corners = false;
      graph_symbol = "tty";
      shown_boxes = "cpu mem net proc";
    };
  };
}

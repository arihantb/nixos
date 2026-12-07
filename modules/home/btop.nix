{ pkgs, ... }:
{
  # btop: the best-looking of the tops. The TTY theme draws with the terminal's
  # own 16 colours, so it follows the desktop's kitty palette. Rounded boxes and braille graphs for smooth curves.
  programs.btop = {
    enable = true;
    # GPU box for the AMD GPU, read through ROCm SMI.
    package = pkgs.btop.override { rocmSupport = true; };
    settings = {
      color_theme = "TTY";
      theme_background = false;
      update_ms = 1000;
      rounded_corners = true;
      graph_symbol = "braille";
      shown_boxes = "cpu mem net proc gpu0";
      # GPU load and memory also in the CPU box.
      show_gpu_info = "Auto";
      proc_gradient = true;
      cpu_single_graph = false;
      mem_graphs = true;
      net_auto = true;
      show_battery = false;
    };
  };
}

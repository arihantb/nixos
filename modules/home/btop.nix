{ pkgs, ... }:
{
  # btop: the best-looking of the tops. The TTY theme draws with the terminal's
  # own 16 colours, so it follows each desktop's kitty palette (sakura and
  # lavender in waifu). Rounded boxes and braille graphs for smooth curves.
  programs.btop = {
    enable = true;
    # GPU box for the NVIDIA card. btop finds the driver's NVML library at
    # runtime; on NixOS that needs the driver path in its runpath, which is all
    # cudaSupport adds here (no CUDA toolkit). While btop is open it keeps the
    # dGPU awake, so it won't power down to save battery until btop closes.
    package = pkgs.btop.override { cudaSupport = true; };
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
      show_battery = true;
    };
  };
}

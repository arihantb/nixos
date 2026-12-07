{ pkgs, calendar }:
let
  # AMD GPU usage + temperature from the amdgpu driver's sysfs files, padded to a
  # fixed width. No amdgpu card: no output, so waybar hides the module.
  gpuStatus = pkgs.writeShellScript "waybar-gpu" ''
    for dev in /sys/class/drm/card*/device; do
      [ -r "$dev/gpu_busy_percent" ] || continue
      busy=$(cat "$dev/gpu_busy_percent")
      temp=$(cat "$dev"/hwmon/hwmon*/temp1_input 2>/dev/null | head -n1)
      printf "%3s%% %3s°C\n" "$busy" "$(( ''${temp:-0} / 1000 ))"
      exit 0
    done
  '';

  # CPU usage from /proc/stat, printed every 2s (waybar's cpu module can't take a
  # custom tooltip, so this replaces it). Same "99%" output as before.
  cpuStatus = pkgs.writeShellScript "waybar-cpu" ''
    read -r _ u n s i w q sq st _ < /proc/stat
    pt=$((u + n + s + i + w + q + sq + st)); pi=$((i + w))
    while sleep 2; do
      read -r _ u n s i w q sq st _ < /proc/stat
      t=$((u + n + s + i + w + q + sq + st)); id=$((i + w))
      dt=$((t - pt)); di=$((id - pi))
      echo "$(( dt > 0 ? 100 * (dt - di) / dt : 0 ))%"
      pt=$t; pi=$id
    done
  '';

  # Open a TUI in a floating kitty window (same size as the Hyprland keybinds use).
  tui = cmd: "hyprctl dispatch 'hl.dsp.exec_cmd(\"kitty -e ${cmd}\", { float = true, size = \"1111 700\" })'";

  # Fixed width (in characters) with right-aligned text so neighbouring modules
  # never shift. Click/scroll actions are added per module.
  fixed = width: {
    tooltip = false;
    min-length = width;
    max-length = width;
    align = 1;
  };

  # Hover text: just the module's name.
  tip = name: {
    tooltip = true;
    tooltip-format = name;
  };
in
{
  layer = "top";

  position = "top";
  height = 28;
  spacing = 0;

  modules-left = [ "hyprland/workspaces" ];
  modules-center = [ "clock" ];
  modules-right = [
    "pulseaudio"
    "network"
    "battery"
    "disk"
    "memory"
    "custom/cpu"
    "temperature"
    "custom/gpu"
  ];

  "hyprland/workspaces" = {
    format = "{name}";
    disable-scroll = true;
  };

  clock = (fixed 17) // {
    format = "{:%a %d %b  %I:%M}"; # 12-hour, no AM/PM
    interval = 60;
    align = 0.5;
    on-click = "${calendar}/bin/minimal-calendar"; # month view, middle of the screen
  };

  # "100%" / "mute". Click: mute, right-click: mixer, scroll: volume.
  pulseaudio =
    (fixed 4)
    // (tip "volume")
    // {
      format = "{volume}%";
      format-muted = "mute";
      scroll-step = 5;
      on-click = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
      on-click-right = tui "pulsemixer";
    };

  # download (9 chars) and upload (10 chars) speed. Click: nmtui.
  network =
    (fixed 20)
    // (tip "network")
    // {
      interval = 2;
      format = "{bandwidthDownBytes:>9} {bandwidthUpBytes:>10}";
      format-disconnected = "offline";
      on-click = tui "nmtui";
    };

  # "100%"
  battery =
    (fixed 4)
    // (tip "battery")
    // {
      interval = 30;
      format = "{capacity}%";
      states = {
        warning = 20;
        critical = 10;
      };
    };

  # used space and percentage, e.g. "95GB (38%)"
  disk =
    (fixed 12)
    // (tip "disk")
    // {
      interval = 60;
      path = "/";
      unit = "GB";
      format = "{specific_used:0.0f}GB ({percentage_used}%)";
    };

  # "71%"
  memory =
    (fixed 4)
    // (tip "ram")
    // {
      interval = 2;
      format = "{percentage}%";
    };

  # "99%"
  "custom/cpu" =
    (fixed 4)
    // (tip "cpu")
    // {
      exec = "${cpuStatus}";
      format = "{}";
    };

  # CPU package temperature, "93°C"
  temperature =
    (fixed 5)
    // (tip "cpu")
    // {
      interval = 2;
      hwmon-path-abs = "/sys/devices/platform/coretemp.0/hwmon";
      input-filename = "temp1_input";
      critical-threshold = 90;
      format = "{temperatureC}°C";
    };

  # "  0%  52°C" / "off"
  "custom/gpu" =
    (fixed 10)
    // (tip "gpu")
    // {
      exec = "${gpuStatus}";
      interval = 2;
      format = "{}";
    };
}

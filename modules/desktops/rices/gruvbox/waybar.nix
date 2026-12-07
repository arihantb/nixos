{
  layer = "top";
  position = "top";
  height = 36;
  margin-top = 8;
  margin-left = 12;
  margin-right = 12;
  spacing = 4;

  modules-left = [ "hyprland/workspaces" ];
  modules-center = [ "clock" ];
  modules-right = [
    "pulseaudio"
    "network"
    "memory"
    "cpu"
    "battery"
    "tray"
  ];

  "hyprland/workspaces".format = "{name}";
  clock.format = "{:%a %d %b  %I:%M %p}";

  pulseaudio = {
    format = "󰕾 {volume}%";
    format-muted = "󰝟 mute";
    on-click = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
    on-click-right = "pavucontrol";
  };
  network = {
    format-wifi = "󰖩 {essid}";
    format-ethernet = "󰈀 wired";
    format-disconnected = "󰖪 offline";
    max-length = 22;
  };
  memory.format = "󰍛 {percentage}%";
  cpu.format = "󰻠 {usage}%";
  battery = {
    format = "󰁹 {capacity}%";
    format-charging = "󰂄 {capacity}%";
    states = {
      warning = 20;
      critical = 10;
    };
  };
  tray.spacing = 8;
}

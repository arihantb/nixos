{ config, pkgs, ... }:
let
  waybarConfig = (pkgs.formats.json { }).generate "waybar.json" (
    import ./waybar.nix { inherit pkgs; }
  );
  hyprlockConfig = import ./hyprlock.nix {
    inherit pkgs;
    inherit (config.desktops.minimal) login;
  };
in
{
  desktops.minimal = {
    title = "Minimal";

    packages = with pkgs; [
      mako
      adwaita-icon-theme
    ];
    notificationDaemon = "${pkgs.mako}/bin/mako -c ${./mako.conf}";

    kittyConfig = ./kitty.conf;

    wrap = {
      waybar = {
        package = pkgs.waybar;
        args = [
          "-c"
          "${waybarConfig}"
          "-s"
          "${./waybar.css}"
        ];
      };
      rofi = {
        package = pkgs.rofi-wayland;
        args = [
          "-config"
          "${./rofi.rasi}"
        ];
      };
      hyprlock = {
        package = pkgs.hyprlock;
        args = [
          "-c"
          "${hyprlockConfig}"
        ];
      };
    };

    # Built-in Adwaita dark theme.
    environment.GTK_THEME = "Adwaita:dark";

    # Text only.
    environment.POWER_MENU_ARGS = "--no-symbols";
    theme = {
      gtk = "Adwaita-dark";
      icons = "Adwaita";
      cursor = "Adwaita";
    };

    hyprland = {
      exec-once = [ "waybar" ];

      general = {
        gaps_in = 0;
        gaps_out = 0;
        border_size = 1;
        "col.active_border" = "rgb(cccccc)";
        "col.inactive_border" = "rgb(000000)";
        allow_tearing = true;
      };

      # No eye candy: every effect off for minimum GPU work and input latency.
      decoration = {
        rounding = 0;
        blur.enabled = false;
        shadow.enabled = false;
      };

      animations.enabled = false;

      misc = {
        background_color = "rgb(000000)";
        animate_manual_resizes = false;
        animate_mouse_windowdragging = false;
      };

      # Skip compositing for fullscreen apps (games, video).
      render.direct_scanout = 1;

      bind = [
        "$mainMod, N, exec, makoctl dismiss --all"
        "$mainMod SHIFT, N, exec, makoctl restore"
      ];

      # Let fullscreen games tear for lowest latency.
      windowrule = [ "immediate, fullscreen:1" ];
    };
  };
}

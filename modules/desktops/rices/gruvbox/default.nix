{ pkgs, ... }:
let
  wallpaper = ./wallpaper.png;

  waybarConfig = (pkgs.formats.json { }).generate "waybar.json" (import ./waybar.nix);

  hyprlockConfig = pkgs.writeText "hyprlock.conf" ''
    general {
      hide_cursor = true
      ignore_empty_input = true
      fail_timeout = 86400000
    }

    background {
      path = ${wallpaper}
      blur_passes = 3
      blur_size = 6
      brightness = 0.6
    }

    label {
      text = $TIME
      color = rgb(235, 219, 178)
      font_size = 80
      font_family = Maple Mono NF
      position = 0, 140
      halign = center
      valign = center
    }

    input-field {
      size = 280, 50
      rounding = 14
      outline_thickness = 2
      outer_color = rgb(215, 153, 33)
      inner_color = rgb(40, 40, 40)
      font_color = rgb(235, 219, 178)
      fail_color = rgb(204, 36, 29)
      font_family = Maple Mono NF
      placeholder_text =
      fail_text =
      fade_on_empty = false
      position = 0, -40
      halign = center
      valign = center
    }
  '';
in
{
  desktops.gruvbox = {
    title = "Gruvbox";

    packages = with pkgs; [
      swaybg
      swaynotificationcenter
      gruvbox-gtk-theme
      papirus-icon-theme
      bibata-cursors
      pavucontrol # volume mixer (bar right-click)
    ];

    notificationDaemon = "${pkgs.swaynotificationcenter}/bin/swaync -s ${./swaync.css}";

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
        package = pkgs.rofi;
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

    theme = {
      gtk = "Gruvbox-Dark";
      icons = "Papirus-Dark";
      cursor = "Bibata-Modern-Ice";
    };

    login = {
      background = "1d2021";
      border = "d79921";
      text = "ebdbb2";
      hint = "928374";
      error = "fb4934";
      doubleBorder = true;
    };

    # SUPER+S answer box: like rofi here, frosted dark box with the yellow
    # border, the question in a rounded bar, the picked block in yellow.
    ask = {
      bg = "#e6282828";
      fg = "#ebdbb2";
      hint = "#928374";
      accent = "#d79921";
      border = "#d79921";
      width = 640;
      radius = 14;
      inputBg = "#3c3836";
      inputRadius = 10;
      inputPadX = 14;
      inputPadY = 10;
      codeBg = "#32302f";
      codeFg = "#ebdbb2";
      codeBorderWidth = 0;
      codeRadius = 10;
      hoverBg = "#d79921";
      hoverFg = "#282828";
      selectBg = "#d79921";
      selectFg = "#282828";
      prompt = "❯";
      spinner = [
        "⠋"
        "⠙"
        "⠹"
        "⠸"
        "⠼"
        "⠴"
        "⠦"
        "⠧"
        "⠇"
        "⠏"
      ];
    };

    hyprland = {
      exec-once = [
        "waybar"
        "swaybg -m fill -i ${wallpaper}"
      ];

      general = {
        gaps_in = 5;
        gaps_out = 12;
        border_size = 2;
        "col.active_border" = "rgb(d79921) rgb(98971a) 45deg";
        "col.inactive_border" = "rgb(3c3836)";
      };

      decoration = {
        rounding = 12;
        active_opacity = 1.0;
        inactive_opacity = 0.93;
        blur = {
          enabled = true;
          size = 6;
          passes = 3;
        };
        shadow = {
          enabled = true;
          range = 20;
          color = "rgba(00000066)";
        };
      };

      animations = {
        enabled = true;
        bezier = [ "smooth, 0.22, 1, 0.36, 1" ];
        animation = [
          "windows, 1, 4, smooth, popin 85%"
          "border, 1, 5, smooth"
          "fade, 1, 4, smooth"
          "layers, 1, 4, smooth, slide"
          "workspaces, 1, 4, smooth, slide"
        ];
      };

      misc.background_color = "rgb(1d2021)";

      layerrule = [
        "blur, waybar"
        "ignorezero, waybar"
        "blur, rofi"
        "ignorezero, rofi"
        "blur, quick-ask"
        "ignorezero, quick-ask"
      ];

      bind = [
        "$mainMod, N, exec, swaync-client -t"
        "$mainMod SHIFT, N, exec, swaync-client -C"
      ];
    };
  };
}

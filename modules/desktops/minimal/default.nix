{
  config,
  pkgs,
  ...
}:
let
  # Month calendar popup, opened by clicking the bar's clock (./calendar.py).
  calendar = pkgs.stdenv.mkDerivation {
    name = "minimal-calendar";
    dontUnpack = true;
    nativeBuildInputs = with pkgs; [
      wrapGAppsHook3
      gobject-introspection
    ];
    buildInputs = [ pkgs.gtk3 ];
    installPhase = ''
      mkdir -p $out/bin
      printf '#!/bin/sh\nexec ${pkgs.python3.withPackages (p: [ p.pygobject3 ])}/bin/python3 -I ${./calendar.py} "$@"\n' > $out/bin/minimal-calendar
      chmod +x $out/bin/minimal-calendar
    '';
  };

  waybarConfig = (pkgs.formats.json { }).generate "waybar.json" (
    import ./waybar.nix { inherit pkgs calendar; }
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

      pulsemixer # volume mixer (bar right-click)
      tdf # PDFs in the terminal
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

    # Built-in Adwaita dark theme.
    environment.GTK_THEME = "Adwaita:dark";

    # Text only.
    environment.POWER_MENU_ARGS = "--no-symbols";
    theme = {
      gtk = "Adwaita-dark";
      icons = "Adwaita";
      cursor = "Adwaita";
    };

    # SUPER+S answer box: like rofi here, a black box with a thin white line,
    # text only; hover and selection inverted.
    ask = {
      border = "#ffffff";
      borderWidth = 1;
      width = 640;
      padding = 6;
      spacing = 6;
      inputPadX = 4;
      inputPadY = 4;
      inputSize = 14;
      codeBorder = "#333333";
      codePadX = 6;
      codePadY = 4;
      hoverBg = "#cccccc";
      hoverBorder = "#cccccc";
      selectBg = "#cccccc";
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

      windowrule = [
        # Let fullscreen games tear for lowest latency.
        "immediate, fullscreen:1"
        # TUIs started from the launcher.
        "float, class:^(tui)$"
        "size 1111 700, class:^(tui)$"
        # Calendar popup from the bar's clock.
        "float, class:^(calendar)$"
        "center, class:^(calendar)$"
      ];
    };
  };
}

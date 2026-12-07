{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Terminal and TUI only. Apps installed for every desktop (system or home
  # packages) cannot be uninstalled from just this one, so here they are only
  # taken out of the launcher: this desktop's profile comes first in
  # XDG_DATA_DIRS, and its copy of each entry is the app's own plus NoDisplay,
  # so it still opens files (nvim and mpv are the default text and video
  # handlers) but is not listed.
  hiddenApps = with pkgs; {
    mpv = mpv; # video: GUI player
    cups = cups; # "Manage Printing" (opens the CUPS web page)
    codium = vscodium;
    remote-viewer = virt-viewer;
    virt-manager = virt-manager; # VMs: `virsh` instead
    "org.kde.okular" = kdePackages.okular; # PDF: `tdf` instead
    JabRef = jabref;
    gparted = gparted; # disks: `cfdisk` / `parted` instead
    rofi = rofi-unwrapped; # the launcher listing itself
    rofi-theme-selector = rofi-unwrapped;
    nvim = neovim-unwrapped; # "Neovim wrapper"; nvim is a terminal away
  };

  # Launcher entries for the TUIs that replace them; each opens floating, like
  # the bar's clicks do.
  tuiApps = {
    volume = {
      name = "Volume Mixer";
      cmd = "pulsemixer";
      keywords = "audio;sound;pulsemixer;pavucontrol;";
    };
    bluetooth = {
      name = "Bluetooth";
      cmd = "bluetui";
      keywords = "bluetui;headphones;";
    };
    wifi = {
      name = "Wi-Fi";
      cmd = "nmtui";
      keywords = "network;wireless;nmtui;";
    };
  };

  launcherEntries = pkgs.runCommand "minimal-launcher-entries" { } ''
    mkdir -p $out/share/applications
    cd $out/share/applications
    ${lib.concatStrings (
      lib.mapAttrsToList (id: pkg: ''
        sed -e '/^NoDisplay=/d' -e '/^\[Desktop Entry\]/a NoDisplay=true' \
          ${pkg}/share/applications/${id}.desktop > ${id}.desktop
      '') hiddenApps
    )}
    ${lib.concatStrings (
      lib.mapAttrsToList (id: app: ''
        printf '[Desktop Entry]\nType=Application\nName=${app.name}\nKeywords=${app.keywords}\nExec=kitty --class tui -e ${app.cmd}\nTerminal=false\n' > tui-${id}.desktop
      '') tuiApps
    )}
  '';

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
      (lib.hiPrio launcherEntries) # wins over the apps' own entries

      pulsemixer # volume mixer (bar right-click, launcher)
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

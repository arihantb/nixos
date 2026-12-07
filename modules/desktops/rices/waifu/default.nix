{
  inputs,
  lib,
  pkgs,
  username,
  ...
}:
let
  # Look from alexsh-coder/quickshell-dots: a GitHub-dark shell carrying the
  # wallpaper's sakura pink, Maple Mono everywhere. The panels, notifications,
  # OSD, wallpaper and music effects are one Quickshell config (./shell).
  wallpaper = ./wallpaper.jpg;

  gtkTheme = pkgs.catppuccin-gtk.override {
    variant = "mocha";
    accents = [ "pink" ];
  };
  iconTheme = pkgs.catppuccin-papirus-folders.override {
    flavor = "mocha";
    accent = "pink";
  };
  cursors = import ./cursor.nix { inherit pkgs; };

  # ---- The shell ----

  # Quickshell and the Qt modules it loads come from a newer nixpkgs than the
  # system; they only ever run inside the waifu-shell wrapper below.
  shellPkgs = inputs.nixpkgs-shell.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  quickshell = shellPkgs.quickshell;
  qtMultimedia = shellPkgs.qt6.qtmultimedia;

  # The wallpapers from quickshell-dots' v1.0 release (fan art; rights stay with
  # the artists), pinned by hash.
  dotsWallpapers = pkgs.fetchurl {
    url = "https://github.com/alexsh-coder/quickshell-dots/releases/download/v1.0/wallpapers.tar";
    hash = "sha256-S1wzqgOtlbeippG6+WD9mu44W5v3kP4c8iWa9R84bh8=";
  };

  # Wallpapers that come with the desktop; the picker adds ~/Pictures/Wallpapers.
  # The release's folders are flattened. Left out: its copy of sakura-night
  # (nezuko.jpg) and an Arch logo.
  wallpapers = pkgs.runCommand "waifu-wallpapers" { } ''
    mkdir -p $out src
    cp ${wallpaper} $out/sakura-night.jpg
    cp ${../gruvbox/wallpaper.png} $out/nix-snowflake.png
    tar xf ${dotsWallpapers} -C src
    for f in src/Wallpapers/Anime/*; do
      name=$(basename "$f")
      [ "$name" = nezuko.jpg ] || cp "$f" "$out/$name"
    done
    # Three come with hashes for names.
    mv $out/8637ac9c446c5ecabc4b7775635948f1.jpg $out/noir-glance.jpg
    cp "src/Wallpapers/B&W/c13210a09f4a3cb19c19b4b1b2869c0e.jpg" $out/bw-ink.jpg
    cp "src/Wallpapers/B&W/3ccc502e438f46003072aca5f1a19ba4.png" $out/bw-sketch.png
  '';

  # The bar's icons (Material Symbols Rounded, as in quickshell-dots).
  iconFont = "${pkgs.material-symbols}/share/fonts/TTF/MaterialSymbolsRounded.ttf";

  # The QML config with its shaders compiled for Qt's renderer.
  shellConfig =
    pkgs.runCommand "waifu-shell-config" { nativeBuildInputs = [ shellPkgs.qt6.qtshadertools ]; }
      ''
        cp -r ${./shell} $out
        chmod -R u+w $out
        for f in $out/shaders/*.frag; do
          qsb --qt6 -o "$f.qsb" "$f"
        done
      '';

  # Tools the shell runs.
  shellPath = lib.makeBinPath [
    waifuDepth
    pkgs.brightnessctl
    pkgs.cava
    pkgs.coreutils
    pkgs.curl
    pkgs.fd
    pkgs.hyprpicker
    pkgs.hyprsunset
    pkgs.libnotify
    pkgs.power-profiles-daemon
    pkgs.xdg-utils
  ];

  waifuShell = pkgs.writeShellScriptBin "waifu-shell" ''
    # Only this Qt's plugins: never the system's older ones.
    export QML_IMPORT_PATH=${qtMultimedia}/lib/qt-6/qml
    export QT_PLUGIN_PATH=${qtMultimedia}/lib/qt-6/plugins
    unset QML2_IMPORT_PATH QT_QPA_PLATFORMTHEME
    export WAIFU_WALLPAPERS=${wallpapers}
    export WAIFU_DEFAULT_WALLPAPER=${wallpapers}/sakura-night.jpg
    export WAIFU_ICON_FONT=${iconFont}
    export PATH="$PATH:${shellPath}"
    mkdir -p "''${XDG_STATE_HOME:-$HOME/.local/state}/waifu-shell"
    if [ "$1" = ipc ]; then
      shift
      exec ${quickshell}/bin/quickshell ipc -p ${shellConfig} "$@"
    fi
    exec ${quickshell}/bin/quickshell -p ${shellConfig} "$@"
  '';

  # `shellctl panels toggle net`, `shellctl sfx play step`, …
  shellctl = pkgs.writeShellScriptBin "shellctl" ''
    exec ${waifuShell}/bin/waifu-shell ipc call "$@"
  '';

  # The shared keys (../../common.nix) open the shell instead of rofi:
  # SUPER+SHIFT+ESCAPE the power menu, SUPER+V the clipboard history,
  # SUPER+F1 the keybinds; SUPER+SHIFT+B hides the bar.
  shellKey =
    name: args: lib.hiPrio (pkgs.writeShellScriptBin name "exec ${shellctl}/bin/shellctl ${args}");
  shellKeys = [
    (shellKey "power-menu" "panels toggle power")
    (shellKey "clipboard-menu" "panels toggle clipboard")
    (shellKey "show-keybinds" "panels toggle keys")
    (shellKey "toggle_waybar" "bar toggle")
  ];

  # SUPER+M: Spotify in a scratchpad that slides over everything, started on first use.
  musicToggle = pkgs.writeShellScriptBin "music-toggle" ''
    if ! hyprctl clients -j | ${pkgs.jq}/bin/jq -e 'any(.[]; .class | test("^[Ss]potify$"))' >/dev/null; then
      spotify >/dev/null 2>&1 &
    fi
    hyprctl dispatch 'hl.dsp.workspace.toggle_special("music")' >/dev/null
  '';

  # SUPER+SHIFT+Q: kill the focused window's process outright.
  forceKill = pkgs.writeShellScriptBin "force-kill" ''
    pid=$(hyprctl activewindow -j | ${pkgs.jq}/bin/jq -r '.pid // empty')
    [ -n "$pid" ] && [ "$pid" -gt 1 ] && kill -9 "$pid"
  '';

  # Netflix has no Linux app: it runs in its own Chrome window (Chrome ships the
  # Widevine DRM Netflix needs), with its own launcher entry and icon.
  netflix = pkgs.symlinkJoin {
    name = "netflix";
    paths = [
      (pkgs.writeShellScriptBin "netflix" ''
        exec ${pkgs.google-chrome}/bin/google-chrome-stable --app=https://www.netflix.com --class=netflix --user-data-dir="''${XDG_DATA_HOME:-$HOME/.local/share}/netflix-app" "$@"
      '')
      (pkgs.makeDesktopItem {
        name = "netflix";
        desktopName = "Netflix";
        genericName = "Films and series";
        comment = "Watch Netflix in its own window";
        exec = "netflix";
        icon = "netflix";
        categories = [
          "AudioVideo"
          "Video"
        ];
        startupWMClass = "netflix";
      })
    ];
  };

  # ---- fastfetch ----

  # The wallpaper's face, rounded, as the logo.
  fetchLogo = pkgs.runCommand "waifu-fetch-logo.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick ${wallpaper} -gravity north -crop 46%x82%+0+0 +repage \
      -resize 480x480^ -gravity center -extent 480x480 \
      \( -size 480x480 xc:none -fill white -draw "roundrectangle 0,0 479,479 56,56" \) \
      -compose DstIn -composite $out
  '';
  fastfetchConfig = pkgs.replaceVars ./fastfetch.jsonc { logo = fetchLogo; };

  # ---- Lock screen ----

  # The depth effect: the clock behind the wallpaper's subject (./lock-depth.py).
  # BiRefNet-lite (rembg) cuts the subject out once per wallpaper, ~1 min on the
  # CPU at low priority; the shell runs this whenever the wallpaper changes.
  depthModel = pkgs.fetchurl {
    url = "https://github.com/danielgatis/rembg/releases/download/v0.0.0/BiRefNet-general-bb_swin_v1_tiny-epoch_232.onnx";
    hash = "sha256-VgACQ3b1cqVXhwpesK+x5ZYWNr704eIhMgJUZ9DwMzM=";
  };
  depthModels = pkgs.linkFarm "rembg-models" [
    {
      name = "birefnet-general-lite.onnx";
      path = depthModel;
    }
  ];
  depthPython = pkgs.python3.withPackages (p: [
    p.rembg
    p.pillow
    p.numpy
  ]);
  waifuDepth = pkgs.writeShellScriptBin "waifu-depth" ''
    export U2NET_HOME=${depthModels} MODEL_CHECKSUM_DISABLED=1 OMP_NUM_THREADS=4
    export PATH="$PATH:${pkgs.hyprland}/bin"
    exec ${pkgs.coreutils}/bin/nice -n 19 ${depthPython}/bin/python3 -I ${./lock-depth.py} \
      --font ${pkgs.maple-mono.NF}/share/fonts/truetype/MapleMono-NF-ExtraBold.ttf "$@"
  '';

  # hyprlock reads the wallpaper, clock and cut-out from lock.conf; this makes
  # sure there is one (a plain version takes a moment) before it starts.
  lockConf = "/home/${username}/.local/state/waifu-shell/lock.conf";
  hyprlockStart = pkgs.writeShellScriptBin "hyprlock" ''
    [ -s ${lockConf} ] || ${waifuDepth}/bin/waifu-depth --plain >/dev/null 2>&1
    exec ${pkgs.hyprlock}/bin/hyprlock "$@"
  '';

  # mpv that tells the shell what it plays (now-playing pill, visualizer, lyrics).
  mpv = pkgs.mpv.override { scripts = [ pkgs.mpvScripts.mpris ]; };

  hyprlockConfig = pkgs.writeText "hyprlock.conf" ''
    $font = Maple Mono NF

    general {
      hide_cursor = true
      ignore_empty_input = true
      fail_timeout = 2000
    }

    # Everything eases in and out, nothing snaps.
    animations {
      enabled = true
      bezier = easeOut, 0.16, 1, 0.3, 1
      bezier = smooth, 0.45, 0, 0.55, 1
      animation = fadeIn, 1, 8, easeOut
      animation = fadeOut, 1, 6, smooth
      animation = inputFieldColors, 1, 5, smooth
      animation = inputFieldFade, 1, 5, smooth
      animation = inputFieldWidth, 1, 4, easeOut
      animation = inputFieldDots, 1, 3, easeOut
    }

    # The wallpaper (uncropped, unblurred), date and clock, with the subject cut
    # out and laid over the clock when there is room: written by waifu-depth.
    source = ${lockConf}

    # Dark glass field at the foot of the picture, with a sakura glow when typing.
    input-field {
      size = 380, 56
      rounding = 18
      outline_thickness = 2
      outer_color = rgba(ffffff00)
      inner_color = rgba(13, 17, 23, 0.62)
      font_color = rgba(ffffffdd)
      font_family = $font
      check_color = rgba(f4a8dfaa)
      fail_color = rgba(ff6b81cc)
      capslock_color = rgba(ffc3a0aa)
      placeholder_text = <span foreground="##ffffff77">Password</span>
      fail_text = <span foreground="##ffffffaa"><i>$FAIL</i></span>
      fade_on_empty = false
      dots_size = 0.25
      dots_spacing = 0.35
      dots_center = true
      shadow_passes = 2
      shadow_size = 6
      shadow_color = rgba(00000055)
      position = 0, 150
      halign = center
      valign = bottom
      zindex = 3
    }

    # The playing track, if any.
    label {
      text = cmd[update:2000] ${pkgs.playerctl}/bin/playerctl metadata --format '♪  {{title}}  ·  {{artist}}' 2>/dev/null
      color = rgba(f4a8dfcc)
      font_size = 11
      font_family = $font
      shadow_passes = 2
      shadow_size = 4
      shadow_color = rgba(00000088)
      position = 0, 95
      halign = center
      valign = bottom
      zindex = 3
    }

    # A little greeting at the foot of the screen.
    label {
      text = ✿  hi, $USER
      color = rgba(f4a8dfcc)
      font_size = 11
      font_family = $font
      shadow_passes = 2
      shadow_size = 4
      shadow_color = rgba(00000088)
      position = 0, 45
      halign = center
      valign = bottom
      zindex = 3
    }
  '';

  # Layers that get frosted glass behind their translucent parts.
  frosted = "^(waifu-(center|launcher|clipboard|keys|settings|picker|power|overview|toasts|osd)|quick-ask)$";
in
{
  fonts.packages = [
    pkgs.maple-mono.NF
    pkgs.material-symbols
  ];

  # nm-applet would add a second Wi-Fi icon to the bar's tray. It does not start
  # in this desktop (the shell's Wi-Fi menu takes its place); other desktops
  # still get it. Without it, Wi-Fi passwords are asked by the shell's menu and
  # VPNs come up with `nmcli --ask connection up <name>`.
  systemd.user.services.nm-applet.unitConfig.ConditionEnvironment = "!WAIFU_SESSION=1";

  desktops.waifu = {
    title = "Waifu";

    packages =
      shellKeys
      ++ (with pkgs; [
        gtkTheme
        iconTheme
        cursors

        waifuShell
        shellctl
        hyprpicker # colour picker (quick settings, launcher "!")
        musicToggle
        forceKill
        cava
        pavucontrol # volume mixer (bar right-click)

        waifuDepth

        # Terminal: powerline prompt
        starship

        # Music and films
        spotify
        spotify-player # Spotify in the terminal
        netflix
        stremio-linux-shell # films and series
        miru # anime streaming
        ani-cli # anime from the terminal
        (lib.hiPrio mpv)
      ]);

    # The shell is the notification daemon too.
    notificationDaemon = "${waifuShell}/bin/waifu-shell --no-duplicate";

    kittyConfig = ./kitty.conf;

    wrap = {
      hyprlock = {
        package = hyprlockStart;
        args = [
          "-c"
          "${hyprlockConfig}"
        ];
      };
      fastfetch = {
        package = pkgs.fastfetch;
        args = [
          "-c"
          "${fastfetchConfig}"
        ];
      };
    };

    environment = {
      # libadwaita (GTK 4) apps only follow a theme named here.
      GTK_THEME = "catppuccin-mocha-pink-standard";
      # nm-applet stays off here (see below): the bar's Wi-Fi menu replaces it.
      WAIFU_SESSION = "1";
      # The prompt zsh uses in this desktop.
      STARSHIP_CONFIG = "${./starship.toml}";
    };

    theme = {
      gtk = "catppuccin-mocha-pink-standard";
      icons = "Papirus-Dark";
      cursor = "waifu-dot";
      cursorSize = 32;
      font = "Maple Mono NF 10.5";
    };

    login = {
      background = "0d1117";
      border = "f4a8df";
      text = "e6edf3";
      hint = "8b949e";
      error = "ff6b81";
    };

    # SUPER+S answer box: the shell's launcher card (shell/services/Theme.qml):
    # frosted night panel, dimmed screen, rounded search field, sakura accents.
    ask = {
      bg = "#f00e1219";
      fg = "#f0f4f8";
      hint = "#a3adba";
      error = "#ff7a8e";
      accent = "#f4a8df";
      border = "#e63b4555";
      borderWidth = 1;
      backdrop = "#40000000";
      shadow = true;
      width = 660;
      top = 0.18;
      radius = 20;
      spacing = 12;
      inputBg = "#1a212c";
      inputBorder = "#3b4555";
      inputBorderFocus = "#8cf4a8df";
      inputRadius = 16;
      inputHeight = 52;
      inputPadX = 14;
      codeBg = "#242d3a";
      codeFg = "#f0f4f8";
      codeBorderWidth = 1;
      codeBorder = "#00000000";
      codeRadius = 14;
      codePadX = 14;
      codePadY = 10;
      hoverBg = "#2ef4a8df";
      hoverFg = "#f0f4f8";
      hoverBorder = "#8cf4a8df";
      selectBg = "#f4a8df";
      selectFg = "#2b1026";
      smallSize = 12;
      prompt = "";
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
      # The shell is the bar too.
      exec-once = [ "waifu-shell --no-duplicate" ];

      general = {
        gaps_in = 5;
        gaps_out = 14;
        border_size = 2;
        "col.active_border" = "rgba(f4a8dfee) rgba(b9a6ffee) 45deg";
        "col.inactive_border" = "rgba(30363daa)";
      };

      decoration = {
        rounding = 12;
        rounding_power = 2;
        active_opacity = 1.0;
        inactive_opacity = 0.95;
        blur = {
          enabled = true;
          size = 5;
          passes = 2;
          vibrancy = 0.1696;
          noise = 0.01;
          popups = true;
        };
        shadow = {
          enabled = true;
          range = 14;
          render_power = 3;
          color = "rgba(05070bcc)";
        };
      };

      # The upstream motion: quick, soft landings, windows pop in.
      animations = {
        enabled = true;
        bezier = [
          "easeOutQuint, 0.23, 1, 0.32, 1"
          "easeInOutCubic, 0.65, 0.05, 0.36, 1"
          "linear, 0, 0, 1, 1"
          "almostLinear, 0.5, 0.5, 0.75, 1"
          "quick, 0.15, 0, 0.1, 1"
          "specialWorkSwitch, 0.05, 0.7, 0.1, 1"
        ];
        animation = [
          "global, 1, 10, default"
          "border, 1, 5.39, easeOutQuint"
          "windows, 1, 4.79, easeOutQuint"
          "windowsIn, 1, 4.1, easeOutQuint, popin 87%"
          "windowsOut, 1, 1.49, linear, popin 87%"
          "fadeIn, 1, 1.73, almostLinear"
          "fadeOut, 1, 1.46, almostLinear"
          "fade, 1, 3.03, quick"
          "layers, 1, 3.81, easeOutQuint"
          "layersIn, 1, 4, easeOutQuint, fade"
          "layersOut, 1, 1.5, linear, fade"
          "fadeLayersIn, 1, 1.79, almostLinear"
          "fadeLayersOut, 1, 1.39, almostLinear"
          "workspaces, 1, 3, easeOutQuint, slidefade 15%"
          "specialWorkspace, 1, 4, specialWorkSwitch, slidefadevert 15%"
        ];
      };

      misc.background_color = "rgb(0d1117)";

      layerrule = [
        # The shell animates its own panels.
        "noanim, ^(waifu-.*)$"
        "blur, ${frosted}"
        "ignorealpha 0.4, ${frosted}"
      ];

      windowrule = [
        "float, class:^(floating-nmtui)$"
        "size 900 600, class:^(floating-nmtui)$"
        # Spotify lives in the music scratchpad (SUPER+M).
        "workspace special:music, class:^([Ss]potify)$"
        "idleinhibit focus, class:^(netflix)$"
      ];

      # Tabbed groups (SUPER+G) in the theme's colours.
      group = {
        "col.border_active" = "rgba(f4a8dfee) rgba(b9a6ffee) 45deg";
        "col.border_inactive" = "rgba(30363daa)";
        groupbar = {
          font_family = "Maple Mono NF";
          font_size = 11;
          height = 18;
          gradients = true;
          "col.active" = "rgba(f4a8dfcc)";
          "col.inactive" = "rgba(1f2733cc)";
          text_color = "rgb(e6edf3)";
        };
      };

      # The keys from quickshell-dots that do not clash with the shared ones
      # in ../../common.nix (those win: SUPER+L focuses right, SUPER+SHIFT+N
      # clears notifications, Print and SUPER+Print keep their area shots).
      bind = [
        "$mainMod, R, exec, shellctl panels toggle launcher"
        "$mainMod, T, exec, kitty"
        "$mainMod, I, exec, shellctl panels toggle quicksettings"
        "$mainMod, comma, exec, shellctl panels toggle settings"
        "$mainMod, N, exec, shellctl panels toggle center"
        "$mainMod SHIFT, N, exec, shellctl notifications clear"
        "$mainMod, Tab, exec, shellctl panels toggle overview"
        "$mainMod, D, exec, shellctl panels toggle launcher"
        "$mainMod, M, exec, music-toggle"
        "$mainMod SHIFT, M, exec, shellctl panels toggle media"
        "$mainMod SHIFT, W, exec, shellctl panels toggle picker"
        # SUPER+S is the AI search box (../../common.nix); the scratchpad is on A.
        "$mainMod, A, togglespecialworkspace, magic"
        "$mainMod SHIFT, A, movetoworkspace, special:magic"
        "$mainMod, bracketleft, workspace, e-1"
        "$mainMod, bracketright, workspace, e+1"
        "$mainMod, G, togglegroup"
        "$mainMod SHIFT, Q, exec, force-kill"
        "SHIFT, Print, exec, record area"
        "CTRL ALT, Delete, exec, shellctl panels toggle power"

        # This desktop's own
        "$mainMod ALT, bracketleft, exec, shellctl wallpaper previous"
        "$mainMod ALT, bracketright, exec, shellctl wallpaper next"
        "$mainMod ALT, N, exec, shellctl toggle night"
        "$mainMod ALT, D, exec, shellctl toggle dnd"
        "$mainMod ALT, C, exec, shellctl idle caffeine"
        "$mainMod ALT, G, exec, shellctl game toggle"
      ];

      # Caps Lock still toggles; the shell only reads the new state for its OSD.
      bindn = [
        ", Caps_Lock, exec, shellctl osd caps"
      ];
    };
  };
}

{
  config,
  lib,
  pkgs,
  ...
}:
let
  hyprland = config.programs.hyprland.package;
  hyprlandLua = import ./hyprland-lua.nix { inherit lib; };

  # Environment shared by all desktops: run apps natively on Wayland.
  commonEnvironment = {
    GDK_BACKEND = "wayland,x11";
    QT_QPA_PLATFORM = "wayland;xcb";
    QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
    SDL_VIDEODRIVER = "wayland";
    CLUTTER_BACKEND = "wayland";
    MOZ_ENABLE_WAYLAND = "1";
    NIXOS_OZONE_WL = "1";
    _JAVA_AWT_WM_NONEREPARENTING = "1";

    XDG_CURRENT_DESKTOP = "Hyprland";
    XDG_SESSION_DESKTOP = "Hyprland";
    XDG_SESSION_TYPE = "wayland";

    # Keep grimblast from hiding the cursor in screenshots.
    GRIMBLAST_HIDE_CURSOR = "0";

    # Nvidia: no G-Sync/VRR (offload GPU).
    __GL_GSYNC_ALLOWED = "0";
    __GL_VRR_ALLOWED = "0";
  };

  mkSession =
    name: cfg:
    let
      # Hyprland only reads Lua configs since 0.57; ./hyprland-lua.nix translates
      # the settings, and the build fails if Hyprland reports any error in them.
      hyprConf =
        pkgs.runCommand "hyprland-${name}.lua"
          {
            config = hyprlandLua.generate {
              attrs = cfg.hyprland;
              startup = [
                "${pkgs.dbus}/bin/dbus-update-activation-environment --systemd --all && systemctl --user start hyprland-session.target"
              ];
            };
            passAsFile = [ "config" ];
          }
          ''
            cp "$configPath" $out
            export HOME=$TMPDIR XDG_RUNTIME_DIR=$TMPDIR
            if ! ${hyprland}/bin/Hyprland --verify-config --config $out > log 2>&1; then
              sed -n '/Config parsing result/,$p' log >&2
              exit 1
            fi
          '';

      kittyDir = pkgs.runCommand "kitty-${name}" { } ''
        mkdir $out && cp ${cfg.kittyConfig} $out/kitty.conf
      '';

      gtkIni = pkgs.writeTextDir "gtk/settings.ini" (
        lib.generators.toINI { } {
          Settings = {
            gtk-application-prefer-dark-theme = 1;
            gtk-theme-name = cfg.theme.gtk;
            gtk-icon-theme-name = cfg.theme.icons;
            gtk-cursor-theme-name = cfg.theme.cursor;
            gtk-cursor-theme-size = cfg.theme.cursorSize;
            gtk-font-name = cfg.theme.font;
          };
        }
      );

      xdgConfig = pkgs.runCommand "xdg-${name}" { } ''
        mkdir -p $out
        ln -s ${gtkIni}/gtk $out/gtk-3.0
        ln -s ${gtkIni}/gtk $out/gtk-4.0
      '';

      # Programs with their config baked in (compiled wrapper: no shell start-up cost).
      wrapped = pkgs.runCommand "wrapped-${name}" { nativeBuildInputs = [ pkgs.makeBinaryWrapper ]; } ''
        mkdir -p $out/bin
        ${lib.concatStrings (
          lib.mapAttrsToList (bin: w: ''
            makeWrapper ${lib.getExe' w.package bin} $out/bin/${bin} \
              --add-flags ${lib.escapeShellArg (lib.escapeShellArgs w.args)}
          '') cfg.wrap
        )}
      '';

      # Only programs, launcher entries and themes: no D-Bus or systemd units.
      profile = pkgs.buildEnv {
        name = "desktop-${name}-profile";
        paths =
          [
            (lib.hiPrio wrapped)
            pkgs.kitty
          ]
          ++ cfg.packages
          ++ lib.mapAttrsToList (_: w: w.package) cfg.wrap;
        pathsToLink = [
          "/bin"
          "/share/applications"
          "/share/icons"
          "/share/themes"
        ];
        ignoreCollisions = true;
      };

      # Everything the session points at, linked at /etc/desktops/<name> and used
      # through that path: a rebuild (even `nixos-rebuild test`) swaps the link, so a
      # running session picks up new configs on `hyprctl reload` or a program restart,
      # without logging out. Store paths would stay pinned to the login-time build.
      files = pkgs.linkFarm "desktop-${name}-files" {
        "profile" = profile;
        "hyprland.lua" = hyprConf;
        "kitty" = kittyDir;
        "xdg" = xdgConfig;
      };
      dir = "/etc/desktops/${name}";

      environment =
        commonEnvironment
        // {
          KITTY_CONFIG_DIRECTORY = "${dir}/kitty";
          XCURSOR_THEME = cfg.theme.cursor;
          XCURSOR_SIZE = toString cfg.theme.cursorSize;
          DESKTOP_HYPR_CONF = "${dir}/hyprland.lua";
          DESKTOP_NOTIFYD = cfg.notificationDaemon;
        }
        // cfg.environment;

      leftovers = lib.attrNames environment ++ [
        "PATH"
        "XDG_DATA_DIRS"
        "XDG_CONFIG_DIRS"
        "XCURSOR_PATH"
        "WAYLAND_DISPLAY"
        "DISPLAY"
        "HYPRLAND_INSTANCE_SIGNATURE"
      ];

      # GTK reads these from the user's dconf database, so each desktop puts its own
      # values back at login (written only when different, without delaying startup).
      interface = {
        color-scheme = "prefer-dark";
        gtk-theme = cfg.theme.gtk;
        icon-theme = cfg.theme.icons;
        cursor-theme = cfg.theme.cursor;
        font-name = cfg.theme.font;
      };
    in
    {
      inherit files;
      launcher = pkgs.writeShellScriptBin "desktop-${name}" ''
        ${lib.toShellVars environment}
        export ${toString (lib.attrNames environment)}
        export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/keyring/ssh"
        export PATH="${dir}/profile/bin:$PATH"
        export XDG_DATA_DIRS="${dir}/profile/share:$XDG_DATA_DIRS"
        export XDG_CONFIG_DIRS="${dir}/xdg:$XDG_CONFIG_DIRS"
        export XCURSOR_PATH="${dir}/profile/share/icons''${XCURSOR_PATH:+:$XCURSOR_PATH}"

        (
          set_key() {
            key="/org/gnome/desktop/interface/$1"
            [ "$(${pkgs.dconf}/bin/dconf read "$key")" = "$2" ] || ${pkgs.dconf}/bin/dconf write "$key" "$2"
          }
          ${lib.concatStrings (
            lib.mapAttrsToList (k: v: ''
              set_key ${k} ${lib.escapeShellArg "'${v}'"}
            '') interface
          )}
          set_key cursor-size ${toString cfg.theme.cursorSize}
        ) >/dev/null 2>&1 &

        # Leave nothing behind for the next session, even if the user manager stays alive
        # (e.g. the same user is also logged in on a TTY or over SSH).
        cleanup() {
          systemctl --user stop graphical-session.target \
            'xdg-desktop-portal*.service' 'dbus-*org.freedesktop.Notifications*.service'
          systemctl --user unset-environment ${toString leftovers}
        }
        trap cleanup EXIT
        trap 'exit 0' HUP INT TERM

        # start-hyprland: the watchdog Hyprland asks to be started by (crash recovery).
        ${pkgs.systemd}/bin/systemd-cat -t desktop-${name} ${hyprland}/bin/start-hyprland --path ${hyprland}/bin/Hyprland -- --config ${dir}/hyprland.lua
      '';
    };

  sessions = lib.mapAttrs mkSession config.desktops;
in
{
  # Only the small launcher scripts are visible system-wide.
  environment.systemPackages = lib.mapAttrsToList (_: s: s.launcher) sessions;

  # Each desktop's programs and configs at a stable path (see `files` above).
  environment.etc =
    lib.mapAttrs' (name: s: lib.nameValuePair "desktops/${name}" { source = s.files; }) sessions
    //
      # Session entries at a stable path, so the login screen remembers the choice across rebuilds.
      lib.mapAttrs' (
        name: cfg:
        lib.nameValuePair "desktop-sessions/${name}.desktop" {
          text = ''
            [Desktop Entry]
            Type=Application
            Name=${cfg.title}
            Exec=desktop-${name}
            DesktopNames=Hyprland
          '';
        }
      ) config.desktops;

  systemd.user.targets.hyprland-session = {
    description = "Hyprland compositor session";
    bindsTo = [ "graphical-session.target" ];
    wants = [ "graphical-session-pre.target" ];
    after = [ "graphical-session-pre.target" ];
  };

  # One D-Bus entry for all desktops; starts the running desktop's own daemon on demand.
  services.dbus.packages = [
    (pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.Notifications.service" ''
      [D-BUS Service]
      Name=org.freedesktop.Notifications
      Exec=${pkgs.writeShellScript "desktop-notifyd" "exec \${DESKTOP_NOTIFYD:?no desktop running}"}
    '')
  ];

  # Logging out ends everything the desktop started, immediately.
  services.logind = {
    settings.Login = {
      KillUserProcesses = true;
      UserStopDelaySec = 0;
    };
  };
}

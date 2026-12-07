{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  greeter = pkgs.callPackage ../desktops/greeter { };
  cacheDir = "/var/cache/desktop-greeter";
  runDir = "/run/desktop-greeter";
  marker = "${runDir}/crashed";
  systemctl = "/run/current-system/sw/bin/systemctl";

  # Minimal first (it's the default), then any other desktops.
  names = [ "minimal" ] ++ lib.remove "minimal" (lib.attrNames config.desktops);

  greeterConfig = (pkgs.formats.json { }).generate "desktop-greeter.json" {
    DefaultUser = username;
    CacheDir = cacheDir;
    Marker = marker;
    Poweroff = [
      systemctl
      "poweroff"
    ];
    Reboot = [
      systemctl
      "reboot"
    ];
    Sessions = map (name: {
      ID = name;
      Title = config.desktops.${name}.title;
      Command = "desktop-${name}";
      Theme = config.desktops.${name}.login;
    }) names;
  };

  tuigreet = lib.escapeShellArgs [
    "${pkgs.tuigreet}/bin/tuigreet"
    "--sessions"
    "/etc/desktop-sessions"
    "--cmd"
    "desktop-minimal"
    "--remember"
    "--remember-user-session"
    "--asterisks"
    "--width"
    "40"
    "--theme"
    "container=black;border=gray;title=black;greet=gray;text=gray;prompt=gray;input=gray;time=gray;action=darkgray;button=darkgray"
  ];
in
{
  services.greetd = {
    enable = true;
    settings.default_session.command = "${pkgs.writeShellScript "login-screen" ''
      if [ ! -e ${marker} ]; then
        ${lib.getExe greeter} ${greeterConfig} 2>>${cacheDir}/error.log && exit 0
      fi

      # It crashed, now or on the previous start: use tuigreet until someone has logged in.
      printf '\033]R\033[0m\033[2J\033[H\033[?25h'
      ${pkgs.coreutils}/bin/stty sane
      ${tuigreet}
      status=$?
      # If greetd itself is going down, it stops this script here and the marker stays.
      [ $status = 0 ] || ${pkgs.coreutils}/bin/sleep 2
      ${pkgs.coreutils}/bin/rm -f ${marker}
      exit $status
    ''}";
  };

  systemd.tmpfiles.rules = [
    "d ${cacheDir} 0700 greeter greeter - -"
    "d ${runDir} 0700 greeter greeter - -"
  ];

  systemd.services.greetd.serviceConfig = {
    # The default (Type=idle) holds the login back by up to 5s while any other boot job is running.
    Type = lib.mkForce "simple";

    # Always come back, even if both the greeter and tuigreet fail. The delay keeps
    # repeated failures below the rate limit at which systemd would give up.
    Restart = lib.mkForce "always";
    RestartSec = 2;

    # Keep log output off the login screen.
    StandardInput = "tty";
    StandardOutput = "tty";
    StandardError = "journal";
    TTYReset = true;
    TTYVHangup = true;
    TTYVTDisallocate = true;
  };

  # Keyboard layout for the console.
  console.keyMap = "us";
}

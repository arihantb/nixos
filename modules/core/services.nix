{ lib, host, ... }:
{
  services = {
    # dbus-broker: faster drop-in replacement for the reference dbus daemon.
    dbus.implementation = "broker";

    # Store credentials and SSH keys (used by browsers, git, etc.).
    gnome.gnome-keyring.enable = true;

    # Weekly TRIM for SSDs.
    fstrim.enable = true;

    # Cap the systemd journal so it never grows large or slows boot.
    journald.settings.Journal = {
      SystemMaxUse = "100M";
      RuntimeMaxUse = "50M";
    };

    # Ignore short presses of the power button.
    logind.settings.Login.HandlePowerKey = "ignore";

    # Streams the screen; not on lean machines.
    sunshine = lib.mkIf (!(host.lean or false)) {
      enable = true;
      autoStart = true;
      capSysAdmin = true;
      openFirewall = true;
    };
  };

  systemd = {
    # Don't block boot waiting for the network to come up.
    services.NetworkManager-wait-online.enable = false;
    network.wait-online.enable = false;

    # Don't hang on shutdown when a service is slow to stop.
    settings.Manager.DefaultTimeoutStopSec = "10s";
    user.settings.Manager.DefaultTimeoutStopSec = "10s";
  };
}

{ ... }:
{
  programs.nh = {
    # Enable the `nh` tool (Nix Helper), which simplifies flake-based NixOS management.
    enable = true;

    clean = {
      # Automatically clean up old generations of system profiles.
      enable = true;

      # Keep generations from the past 7 days and at least 5 total.
      extraArgs = "--keep-since 7d --keep 5";
    };

    # Path to the flake used for system configuration.
    flake = "/nixos";
  };

  # The system is built from /nixos, not /etc/nixos. Link the flake there so a
  # plain `sudo nixos-rebuild switch` (which looks in /etc/nixos) uses it too.
  systemd.tmpfiles.rules = [ "L+ /etc/nixos/flake.nix - - - - /nixos/flake.nix" ];

  # A missed weekly clean would otherwise run immediately at boot and compete for disk and CPU.
  systemd = {
    # Usually lands well after boot (random point within an hour).
    timers.nh-clean.timerConfig.RandomizedDelaySec = "1h";

    # Stay out of the way whenever it does run.
    services.nh-clean.serviceConfig = {
      Nice = 19;
      CPUSchedulingPolicy = "idle";
      IOSchedulingClass = "idle";
    };
  };
}

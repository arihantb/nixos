{ pkgs, version, ... }:
{
  nix = {
    # Newest Nix release instead of the (older) default stable one.
    package = pkgs.nixVersions.latest;

    settings = {
      # Deduplicate the Nix store.
      auto-optimise-store = true;

      experimental-features = [
        "nix-command"
        "flakes"
      ];

      # Binary cache for Hyprland (avoids compiling it locally).
      substituters = [ "https://hyprland.cachix.org" ];
      trusted-public-keys = [
        "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      ];
    };

    # Build in the background so the desktop stays responsive during rebuilds.
    daemonCPUSchedPolicy = "idle";
    daemonIOSchedClass = "idle";
  };

  # Skip building NixOS manual/option docs on every rebuild (man pages stay).
  documentation = {
    nixos.enable = false;
    info.enable = false;
    doc.enable = false;
  };

  time.timeZone = "Asia/Kolkata";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings.LC_ALL = "en_US.UTF-8";

  nixpkgs.config.allowUnfree = true;

  system.stateVersion = version;

  environment.systemPackages = with pkgs; [ git ];
}

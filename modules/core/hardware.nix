{
  inputs,
  lib,
  pkgs,
  host,
  ...
}:
let
  # Use the nixpkgs pinned by Hyprland's flake so `mesa` matches Hyprland.
  hyprland-pkgs = inputs.hyprland.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  # Intel GPU (hosts/<name>/host.nix): use Intel's VA-API driver. Other GPUs
  # get theirs from mesa.
  intel = host.graphics.intel or false;
in
{
  hardware = {
    graphics = {
      enable = true;
      package = hyprland-pkgs.mesa;

      # VA-API driver for Intel Gen8+ GPUs (hardware video decode in browsers/mpv).
      extraPackages = lib.optionals intel [ pkgs.intel-media-driver ];

      enable32Bit = true;
    };

    # Proprietary firmware blobs (GPU, WiFi, ...).
    enableRedistributableFirmware = true;
  };

  # Tell apps to use the Intel VA-API driver.
  environment.sessionVariables = lib.mkIf intel { LIBVA_DRIVER_NAME = "iHD"; };
}

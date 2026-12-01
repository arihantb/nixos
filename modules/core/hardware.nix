{ inputs, pkgs, ... }:
let
  # Use the nixpkgs pinned by Hyprland's flake so `mesa` matches Hyprland.
  hyprland-pkgs = inputs.hyprland.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
in
{
  hardware = {
    graphics = {
      enable = true;
      package = hyprland-pkgs.mesa;

      # VA-API driver for Intel Gen8+ GPUs (hardware video decode in browsers/mpv).
      extraPackages = [ pkgs.intel-media-driver ];
    };

    # Proprietary firmware blobs (GPU, WiFi, ...).
    enableRedistributableFirmware = true;
  };

  # Tell apps to use the Intel VA-API driver.
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";
}

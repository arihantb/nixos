{ inputs, pkgs, ... }:
let
  # Use the nixpkgs pinned by Hyprland's flake so `mesa` matches Hyprland.
  hyprland-pkgs = inputs.hyprland.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
in
{
  hardware = {
    # AMD Radeon graphics. Mesa brings OpenGL (radeonsi), Vulkan (RADV) and
    # hardware video decode/encode (VA-API), so no extra driver packages.
    graphics = {
      enable = true;
      package = hyprland-pkgs.mesa;
      enable32Bit = true;
    };

    # AMD CPU microcode updates.
    cpu.amd.updateMicrocode = true;

    # Proprietary firmware blobs (GPU, WiFi, ...).
    enableRedistributableFirmware = true;
  };

  # AMD P-State (EPP): the CPU picks its own clocks, tuned by power-profiles-daemon.
  boot.kernelParams = [ "amd_pstate=active" ];
}

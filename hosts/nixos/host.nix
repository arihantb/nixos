# What is different on this machine. Written by ./install.sh; edit and rebuild
# to change it.
{
  username = "arihant";

  # Desktop themes besides "minimal", which is always installed (it is the
  # login screen's default). Each name is a folder in modules/desktops/rices.
  themes = [
    "gruvbox"
    "waifu"
  ];

  # Where the EFI system partition is mounted (see hardware-configuration.nix).
  esp = "/boot/efi";

  graphics = {
    # Intel integrated GPU: Intel's VA-API driver for hardware video decoding.
    intel = true;

    # NVIDIA GPU. With an integrated GPU too, PRIME offload: the integrated one
    # draws the desktop and apps run on the NVIDIA one with `nvidia-offload`.
    # Bus IDs are from `lspci`, in decimal: "PCI:bus:device:function".
    nvidia = true;
    intelBusId = "PCI:0:2:0";
    nvidiaBusId = "PCI:1:0:0";
    amdgpuBusId = "";
  };

  # NixOS release this machine was installed with.
  stateVersion = "27.05";
}

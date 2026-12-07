# What is different on this machine. Written by ./install.sh; edit and rebuild
# to change it.
{
  username = "arihant";

  # Screens, as Hyprland monitor rules: "output,mode,position,scale". `desc:`
  # matches one physical screen whichever port it is on (`hyprctl monitors`).
  monitors = [
    "desc:ViewSonic Corporation VX2270 SERIES TFA134922136,1920x1080@60,0x0,1"
  ];

  # Where the EFI system partition is mounted (see hardware-configuration.nix).
  esp = "/boot";

  # NixOS release this machine was installed with.
  stateVersion = "27.05";
}

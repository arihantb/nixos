{ ... }:
{
  imports = [
    ./grub-menu.nix
    ./bluetooth.nix
    ./bootloader.nix
    ./console-font.nix
    ./fonts.nix
    ./graphics.nix
    ./hardware.nix
    ./login.nix
    ./network.nix
    ./nh.nix
    ./program.nix
    ./security.nix
    ./services.nix
    ./sound.nix
    ./ssh-copy.nix
    ./swap.nix
    ./system.nix
    ./user.nix
    ./virtualisation.nix
    ./vpn.nix
    ./wayland.nix
    ../desktops
  ];
}

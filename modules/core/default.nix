{ ... }:
{
  imports = [
    ./grub.nix
    ./bootloader.nix
    ./console-font.nix
    ./fonts.nix
    ./hardware.nix
    ./login.nix
    ./network.nix
    ./nh.nix
    ./program.nix
    ./remote-desktop.nix
    ./security.nix
    ./services.nix
    ./sound.nix
    ./ssh-copy.nix
    ./ssh.nix
    ./swap.nix
    ./system.nix
    ./user.nix
    ./vpn.nix
    ./wayland.nix
    ../desktops
  ];
}

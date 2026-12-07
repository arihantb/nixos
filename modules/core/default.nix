{ lib, host, ... }:
{
  imports = [
    ./aarambh.nix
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
    ./remote-desktop.nix
    ./security.nix
    ./services.nix
    ./sound.nix
    ./ssh.nix
    ./swap.nix
    ./system.nix
    ./user.nix
    ./vpn.nix
    ./wayland.nix
    ../desktops
  ]
  # VMs (libvirt, virt-manager): not on lean machines.
  ++ lib.optional (!(host.lean or false)) ./virtualisation.nix;
}

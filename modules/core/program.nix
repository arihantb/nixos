{ ... }:
{
  programs = {
    # Required by GTK apps to store settings.
    dconf.enable = true;

    zsh.enable = true;

    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };

    # Allows running dynamically linked binaries not in the Nix store.
    nix-ld.enable = true;

    # OpenVPN
    nm-applet.enable = true;

    # tmux
    tmux.enable = true;
  };
}

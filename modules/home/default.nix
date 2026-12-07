{ config, lib, host, ... }:
{
  imports = [
    ./bat.nix
    ./browser.nix
    ./btop.nix
    ./fzf.nix
    ./git.nix
    ./nvim
    ./packages.nix
    ./scripts/scripts.nix
    ./xdg-mimes.nix
    ./yazi.nix
    ./zsh
  ]
  # Not on lean machines (nvim is the editor there).
  ++ lib.optional (!(host.lean or false)) ./vscodium.nix;

  # Personal scripts (e.g. `internet`) live here and are callable from anywhere.
  home.sessionPath = [ "$HOME/.local/bin" ];

  home.sessionVariables = {
    GRB_LICENSE_FILE = "${config.home.homeDirectory}/gurobi.lic";
  };
}

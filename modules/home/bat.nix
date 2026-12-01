{ lib, pkgs, ... }:
{
  programs.bat = {
    enable = true;
    config = {
      pager = "less -FR";
      theme = "ansi";
    };
    extraPackages = with pkgs.bat-extras; [ batman ];
  };

  # Home Manager runs at every boot and login waits for it. Rebuilding bat's cache
  # costs ~0.7s and is only useful with custom themes/syntaxes, which we don't have.
  # Drop any old cache instead, so it can't mismatch a newer bat (bat uses its built-in assets).
  home.activation.batCache = lib.mkForce (
    lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run rm -rf "$HOME/.cache/bat"
    ''
  );
}

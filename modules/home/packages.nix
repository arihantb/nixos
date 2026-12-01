{ pkgs, ... }:
{
  home.packages = with pkgs; [
    ## CLI
    eza                               # ls replacement (used by aliases/fzf previews)
    fd                                # find replacement
    ripgrep                           # grep replacement
    tldr
    unzip
    wget
    xdg-utils
    nixfmt-rfc-style                  # nix formatter

    ## Apps (light, keyboard-driven)
    mpv                               # video / audio
    imv                               # images
    zathura                           # PDF

    ## C / C++
    gcc
    gdb
    cmake
    gnumake
    llvmPackages_20.clang-tools

    ## Python (per-project deps: `uv venv` / `uv add`; wheels run via nix-ld)
    python3
    uv

    ## AI
    claude-code
  ];
}

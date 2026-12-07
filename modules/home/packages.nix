{ lib, pkgs, host, ... }:
{
  home.packages = with pkgs; [
    ## CLI
    eza # ls replacement (used by aliases/fzf previews)
    fd # find replacement
    ripgrep # grep replacement
    tldr
    unzip
    wget
    xdg-utils
    nixfmt # nix formatter

    # display
    wlr-randr

    ## Apps (light, keyboard-driven)
    imv # images
    kdePackages.okular # PDF
    jabref # research papers

    ## LaTeX (pdflatex, latexmk, common packages; scheme-full if something's missing)
    (texliveMedium.withPackages (
      ps: with ps; [
        enumitem
        pgfplots
        placeins
        appendixnumberbeamer
        preprint
        titlesec
        fontawesome5
        marvosym
        ragged2e
        latexmk
      ]
    ))

    ## C / C++
    gcc
    gdb
    cmake
    gnumake
    llvmPackages_20.clang-tools

    ## Python (per-project deps: `uv venv` / `uv add`; wheels run via nix-ld)
    # Python with gurobipy (the env provides python3 itself; listing plain
    # python3 too collides on bin/pydoc).
    (python3.withPackages (ps: [ ps.gurobipy ]))
    uv

    # solvers
    gurobi

    ## AI
    antigravity-cli
    claude-code
  ]
  # Media player: not on lean machines.
  ++ lib.optional (!(host.lean or false)) mpv;
}

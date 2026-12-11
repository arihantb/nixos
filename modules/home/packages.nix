{ pkgs, ... }:
{
  home.packages = with pkgs; [
    ## CLI
    eza # ls replacement (used by aliases/fzf previews)
    fd # find replacement
    wget
    nixfmt # nix formatter

    # display
    waypipe

    ## Apps (light, keyboard-driven)
    mpv # video / audio
    imv # images
    kdePackages.okular # PDF
    jabref # research papers
    lan-mouse # remote keyboard-mouse between machines
    smassh # tui typing
    obsidian # note taking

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
  ];
}

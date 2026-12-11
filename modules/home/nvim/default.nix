{ pkgs, ... }:
let
  # Same theme and commit as the old lazy.nvim config (not packaged in nixpkgs).
  moonfly = pkgs.vimUtils.buildVimPlugin {
    pname = "moonfly";
    version = "2025-04-21";
    src = pkgs.fetchFromGitHub {
      owner = "bluz71";
      repo = "vim-moonfly-colors";
      rev = "2a3cade7d47a3f0b13bfe50926e645b8c2a2432f";
      hash = "sha256-Hi48WfoDgLyx+wH8C7612vttqk26CQn69+ip/vJkgGs=";
    };
  };
in
{
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;

    # Remote-plugin hosts slow startup and nothing here needs them.
    withNodeJs = false;
    withPython3 = false;
    withRuby = false;

    plugins = with pkgs.vimPlugins; [
      moonfly # colour scheme

      # Parsers + queries only. Highlighting uses the built-in vim.treesitter.
      (nvim-treesitter.withPlugins (
        p: with p; [
          bash
          c
          cpp
          css
          diff
          gitcommit
          html
          javascript
          json
          lua
          markdown
          markdown_inline
          nix
          python
          query
          regex
          toml
          tsx
          typescript
          vim
          vimdoc
          yaml
        ]
      ))

      nvim-lspconfig # server defaults (lsp/*.lua) for vim.lsp.enable
      blink-cmp # completion, Rust fuzzy matcher
      friendly-snippets # snippets for blink
      conform-nvim # format on save
      fzf-lua # picker: files, grep, buffers, LSP symbols
      fyler-nvim # left sidebar file tree, edited like a buffer (replaces netrw)
      gitsigns-nvim # git hunks in the sign column
      mini-nvim # pairs, surround, ai text-objects
      flash-nvim # jump anywhere in two keystrokes
      better-escape-nvim # jk leaves insert/visual/command/terminal mode
      which-key-nvim # keymap hints

      # Off by default, loaded on <leader>uc or :Copilot.
      {
        plugin = copilot-lua;
        optional = true;
      }

      # Debugger, loaded on the first <leader>d key.
      {
        plugin = nvim-dap;
        optional = true;
      }
      {
        plugin = nvim-dap-python;
        optional = true;
      }
      {
        plugin = nvim-dap-view;
        optional = true;
      }
    ];

    # On nvim's PATH only, not in the user profile.
    extraPackages = with pkgs; [
      # LSP servers
      nixd
      lua-language-server
      clang-tools # clangd + clang-format
      basedpyright
      ruff
      vtsls
      tailwindcss-language-server
      vscode-langservers-extracted # html, css, json, eslint
      bash-language-server
      marksman

      # Formatters / linters
      nixfmt
      stylua
      prettierd
      shfmt
      shellcheck

      # Pickers
      fzf
      ripgrep
      fd
    ];

    initLua = ''
      vim.g.copilot_server = "${pkgs.copilot-language-server}/bin/copilot-language-server"
      vim.g.debugpy_python = "${pkgs.python3.withPackages (p: [ p.debugpy ])}/bin/python"
    ''
    + builtins.readFile ./init.lua
    + builtins.readFile ./statusline.lua;
  };
}

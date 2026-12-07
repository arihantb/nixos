{ pkgs, ... }:
{
  programs.git = {
    # Enables the Git.
    enable = true;

    settings = {
      # Sets the global Git username and email.
      user.name = "arihantb";
      user.email = "arihantbedagkar@gmail.com";

      # Default branch name on new repo.
      init.defaultBranch = "main";

      # Stores credentials in plain text.
      credential.helper = "store";

      # Shows base version during merge conflicts.
      merge.conflictstyle = "diff3";

      # Uses default color scheme for moved lines.
      diff.colorMoved = "default";
    };
  };

  programs.delta = {
    # A better pager for Git.
    enable = true;
    enableGitIntegration = true;

    options = {
      # Show line numbers in diffs.
      line-numbers = true;

      # Side-by-side diff layout.
      side-by-side = true;

      # Fancy diff formatting.
      diff-so-fancy = true;

      # Keyboard navigation for diff hunks.
      navigate = true;
    };
  };

  # Config for lazygit.
  xdg.configFile."lazygit/config.yml".text = ''
    gui:
      border: single
  '';

  home.packages = with pkgs; [
    # TUI for Git commands.
    lazygit
  ];
}

{ ... }:
{
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;

    defaultCommand = "fd --hidden --strip-cwd-prefix --exclude .git";
    changeDirWidget.command = "fd --type=d --hidden --strip-cwd-prefix --exclude .git";

    fileWidget.options = [
      "--preview 'if [ -d {} ]; then eza --tree --color=always {} | head -200; else bat -n --color=always --line-range :500 {}; fi'"
    ];
    changeDirWidget.options = [
      "--preview 'eza --tree --color=always {} | head -200'"
    ];

    defaultOptions = [
      "--color=16"
      "--border=sharp"
      "--prompt='> '"
      "--pointer='>'"
      "--info=right"
    ];
  };
}

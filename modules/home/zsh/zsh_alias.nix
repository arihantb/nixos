{ lib, host, ... }:
{
  programs.zsh = {
    shellAliases = {
      # Utils
      c = "clear";
      cd = "z";
      cat = "bat";
      diff = "delta --diff-so-fancy --side-by-side";
      less = "bat";
      y = "yazi";
    }
    // lib.optionalAttrs (!(host.lean or false)) {
      code = "codium";
    }
    // {
      icat = "kitten icat";
      dsize = "du -hs";
      open = "xdg-open";
      man = "BAT_THEME='default' batman";

      l = "eza -a --group-directories-first -1";
      ll = "eza -a --group-directories-first -1 --no-user --long";
      tree = "eza --tree --group-directories-first";

      # Nixos
      cdnix = if host.lean or false then "cd /nixos && nvim ." else "cd /nixos && codium /nixos";
      nixconf = "nvim /nixos";
      nix-switch = "nh os switch";
      nix-update = "nh os switch --update";
      nix-clean = "nh clean all --keep 5";
      nix-search = "nh search";
      nix-test = "nh os test";

      # Git
      g = "lazygit";
      ga = "git add";
      gaa = "git add --all";
      gs = "git status";
      gb = "git branch";
      gm = "git merge";
      gd = "git diff";
      gpl = "git pull";
      gplo = "git pull origin";
      gps = "git push";
      gpso = "git push origin";
      gpst = "git push --follow-tags";
      gcl = "git clone";
      gc = "git commit";
      gcm = "git commit -m";
      gcma = "git add --all && git commit -m";
      gtag = "git tag -ma";
      gch = "git checkout";
      gchb = "git checkout -b";
      glog = "git log --oneline --decorate --graph";
      glol = "git log --graph --pretty='%Cred%h%Creset -%C(auto)%d%Creset %s %Cgreen(%ar) %C(bold blue)<%an>%Creset'";
      glola = "git log --graph --pretty='%Cred%h%Creset -%C(auto)%d%Creset %s %Cgreen(%ar) %C(bold blue)<%an>%Creset' --all";
      glols = "git log --graph --pretty='%Cred%h%Creset -%C(auto)%d%Creset %s %Cgreen(%ar) %C(bold blue)<%an>%Creset' --stat";

      # User
      nvsens = "nvim ~/Projects/sensei/";
    };

    initContent = ''
      # cdd = up 1, cddd = up 2, ... one extra "d" per level (up to 20).
      () {
        local i name=cd target=
        for i in {1..20}; do
          name+=d
          target+=../
          alias $name="builtin cd $target"
        done
      }
    '';
  };
}

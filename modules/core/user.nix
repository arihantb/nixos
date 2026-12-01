{
  pkgs,
  username,
  version,
  ...
}:
{
  home-manager.users.${username} = {
    home = {
      username = username;
      homeDirectory = "/home/${username}";
      stateVersion = version;
    };

    programs.home-manager.enable = true;
  };

  users.users.${username} = {
    isNormalUser = true;
    description = username;
    extraGroups = [
      "networkmanager"
      "wheel"
      "video"
    ];
    shell = pkgs.zsh;
  };

  nix.settings.allowed-users = [ username ];
}

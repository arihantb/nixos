{
  lib,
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

  # Home Manager re-links the home files at every boot (~7 s on this hard
  # drive). They are already in place from the last rebuild, so let it run in
  # the background instead of holding the login screen back.
  systemd.services."home-manager-${username}".before = lib.mkForce [ ];
}

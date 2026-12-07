{ username, ... }:
{
  # SSH server, reachable only over Tailscale: port 22 is not opened in the
  # firewall, but tailscale0 is a trusted interface (see network.nix).
  # From another machine on the tailnet: ssh <user>@<hostname>
  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      PermitRootLogin = "no";
      AllowUsers = [ username ];
      # Password login is allowed since only tailnet devices can reach port 22.
      # Once your other machines' keys are in authorizedKeys below, set this to
      # false for key-only login.
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  # Public keys (contents of ~/.ssh/id_ed25519.pub) of machines allowed to log in.
  users.users.${username}.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGbjfQQpY7H0QjlXoZV7fAjhucw1HzGaHhWVpEPvPIM9 arihantbedagkar@gmail.com"
  ];
}

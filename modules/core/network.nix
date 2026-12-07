{ pkgs, hostname, ... }:
{
  networking = {
    hostName = hostname;

    networkmanager = {
      enable = true;

      # Use the DNS servers below instead of the ones from DHCP.
      dns = "none";

      # OpenVPN
      plugins = [ pkgs.networkmanager-openvpn ];
    };

    nameservers = [
      "1.1.1.1"
      "8.8.8.8"
    ];

    # Nothing listens for incoming connections, so open no ports.
    firewall = {
      enable = true;
      allowedTCPPorts = [
        22
        5173
        8080
      ];
    };
  };
}

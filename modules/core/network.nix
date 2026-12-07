{ pkgs, hostname, ... }:
{
  networking = {
    hostName = hostname;

    networkmanager = {
      enable = true;

      # OpenVPN
      plugins = [ pkgs.networkmanager-openvpn ];
    };

    # SSH (port 22) is not opened here: it is reachable only over Tailscale,
    # whose interface is trusted below.
    firewall = {
      enable = true;
      allowedTCPPorts = [
        5173
        8080
      ];
      trustedInterfaces = [ "tailscale0" ];
    };
  };

  # Local DNS caching, DHCP-provided DNS per link, and split-DNS for VPNs/Tailscale.
  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNSSEC = "false";
      FallbackDNS = [
        "8.8.8.8"
        "1.1.1.1"
      ];
    };
  };
}

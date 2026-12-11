{ pkgs, hostname, ... }:
{
  networking = {
    hostName = hostname;

    # NTP to the default *.nixos.pool.ntp.org servers is blocked on this
    # network, which left the clock unsynced and drifting. Google's servers
    # answer reliably.
    timeServers = [
      "time.google.com"
      "time1.google.com"
      "time2.google.com"
      "time3.google.com"
    ];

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
        4242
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

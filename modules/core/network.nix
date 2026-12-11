{ pkgs, hostname, ... }:
{
  networking = {
    hostName = hostname;

    networkmanager = {
      enable = true;

      # Let systemd-resolved handle DNS (uses DHCP DNS + local caching).
      dns = "systemd-resolved";

      # Keep Wi-Fi out of power-save mode to avoid wake latency spikes.
      wifi.powersave = false;

      # OpenVPN
      plugins = [ pkgs.networkmanager-openvpn ];
    };

    # Nothing listens for incoming connections, so open no ports.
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

  # Local DNS caching + per-interface DHCP DNS, with Google DNS as fallback.
  services.resolved = {
    enable = true;
    settings.Resolve.FallbackDNS = [
      "8.8.8.8"
      "8.8.4.4"
    ];
  };

  # TCP BBR + tuned buffers for higher single-stream and high-RTT throughput.
  boot = {
    kernelModules = [ "tcp_bbr" ];
    kernel.sysctl = {
      "net.core.default_qdisc" = "fq";
      "net.ipv4.tcp_congestion_control" = "bbr";
      "net.core.rmem_max" = 33554432;
      "net.core.wmem_max" = 16777216;
      "net.ipv4.tcp_rmem" = "4096 131072 33554432";
      "net.ipv4.tcp_wmem" = "4096 65536 16777216";
      "net.ipv4.tcp_slow_start_after_idle" = 0;
      "net.ipv4.tcp_mtu_probing" = 1;
      "net.ipv4.tcp_fastopen" = 3;
    };

    # Keep Intel Wi-Fi in active mode (CAM) for consistent latency.
    extraModprobeConfig = ''
      options iwlmvm power_scheme=1
    '';
  };
}

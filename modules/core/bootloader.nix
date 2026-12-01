{ pkgs, ... }:
{
  boot = {
    # Performance-tuned kernel (low-latency scheduler, desktop defaults).
    kernelPackages = pkgs.linuxPackages_zen;

    kernelParams = [
      # Quiet boot: less console output = faster, cleaner boot.
      "quiet"
      "loglevel=3"
      "rd.udev.log_level=3"
      "udev.log_priority=3"
      "systemd.show_status=auto"

      # No watchdog timers on a desktop/laptop (saves wakeups and a little boot time).
      "nowatchdog"
      "nmi_watchdog=0"
    ];

    # Blacklist watchdog modules that `nowatchdog` doesn't cover.
    blacklistedKernelModules = [
      "iTCO_wdt"
      "iTCO_vendor_support"
    ];

    # Systemd-based initrd: parallel, faster stage 1.
    initrd.systemd.enable = true;

    # Hide kernel messages on the console.
    consoleLogLevel = 3;

    # [Optional]: Uncomment the following to add support for NTFS file system.
    # supportedFilesystems = [ "ntfs" ];

    loader = {
      # Seconds to wait in the boot menu (enough to pick an older generation, short enough not to notice).
      timeout = 2;

      efi = {
        # Allow NixOS to write EFI firmware variables (e.g., to set boot order or entries).
        canTouchEfiVariables = true;

        # Mount point for the EFI System Partition (ESP); this should match `hardware-configuration.nix`.
        efiSysMountPoint = "/boot/efi";
      };

      grub = {
        enable = true;
        efiSupport = true;
        device = "nodev";

        # Don't scan for other OSes on every rebuild; NixOS is the only OS on this machine.
        useOSProber = false;

        # [Optional]: Uncomment the following if `canTouchEfiVariables` doesn't work - installs GRUB as a removable bootloader.
        # efiInstallAsRemovable = true;

        # Keep the boot menu short.
        configurationLimit = 5;

        # Plain text menu: no theme, no splash image.
        splashImage = null;
      };
    };
  };
}

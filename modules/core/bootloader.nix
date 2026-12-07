{ pkgs, host, ... }:
let
  esp = host.esp or "/boot";
in
{
  # Mount the EFI partition only when something opens it (a rebuild), not at
  # every boot: skips its fsck and mount, which sit on the boot's critical path.
  fileSystems.${esp}.options = [
    "noauto"
    "x-systemd.automount"
    "x-systemd.idle-timeout=1min"
  ];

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

    # Hide kernel messages on the console.
    consoleLogLevel = 3;

    # [Optional]: Uncomment the following to add support for NTFS file system.
    # supportedFilesystems = [ "ntfs" ];

    loader = {
      # Seconds the real GRUB waits. The GRUB boot menu (./grub.nix, firmware
      # entry "GRUB") comes first and only hands over to the real GRUB to pick an
      # older generation, so GRUB waits long enough to choose; the menu waits 1 s.
      timeout = 10;

      efi = {
        # Allow NixOS to write EFI firmware variables (e.g., to set boot order or entries).
        canTouchEfiVariables = true;

        # Mount point for the EFI System Partition (ESP), from hosts/<name>/host.nix;
        # it matches `hardware-configuration.nix` (/boot/efi here, /boot on a fresh install).
        efiSysMountPoint = esp;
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

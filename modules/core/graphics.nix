{
  config,
  lib,
  host,
  ...
}:

let
  # GPUs and their bus IDs, from hosts/<name>/host.nix.
  gpu = host.graphics or { };
  intelBusId = gpu.intelBusId or "";
  amdgpuBusId = gpu.amdgpuBusId or "";

  # PRIME offload needs an integrated GPU to draw the desktop.
  offload = intelBusId != "" || amdgpuBusId != "";
in
lib.mkIf (gpu.nvidia or false) {
  hardware = {
    nvidia = {
      # Use kernel mode-setting (KMS) for better multi-monitor support and smoother graphics.
      modesetting.enable = true;

      # Nvidia power management. Experimental, and can cause sleep/suspend to fail.
      # Enable this if you have graphical corruption issues or application crashes after waking up from sleep.
      # This fixes it by saving the entire VRAM memory to /tmp/ instead of just the bare essentials.
      powerManagement.enable = true;

      # Fine-grained power management. Turns off GPU when not in use.
      # Experimental and only works on modern Nvidia GPUs (Turing or newer).
      powerManagement.finegrained = offload;

      # Use the NVidia open source kernel module (not to be confused with the independent third-party "nouveau" open source driver).
      # Support is limited to the Turing and later architectures.
      # Full list of supported GPUs is at: https://github.com/NVIDIA/open-gpu-kernel-modules#compatible-gpus.
      # Only available from driver 515.43.04+.
      open = true;

      # Skip the nvidia-settings GUI (not needed on Wayland).
      nvidiaSettings = false;

      # Nvidia Optimus PRIME is a technology developed by Nvidia to optimize the power consumption and performance of laptops equipped with their GPUs.
      # It seamlessly switches between the integrated graphics, usually from Intel, for lightweight tasks to save power, and the discrete Nvidia GPU for performance-intensive tasks like gaming or video editing.
      # By dynamically balancing graphics power and battery life, Optimus provides the best of both worlds, ensuring that users get longer battery life without sacrificing graphical performance.
      prime = lib.mkIf offload {
        offload = {
          # Enable PRIME offloading (use Intel by default, offload apps to Nvidia when needed).
          enable = true;

          # Enable the `__NV_PRIME_RENDER_OFFLOAD=1` command-line switch for offloading.
          enableOffloadCmd = true;
        };

        # Integrated GPU bus ID (Intel or AMD: PRIME's "primary" GPU).
        intelBusId = lib.mkIf (intelBusId != "") intelBusId;
        amdgpuBusId = lib.mkIf (amdgpuBusId != "") amdgpuBusId;

        # Set Nvidia GPU bus ID (needed for offloading and X11 config).
        nvidiaBusId = gpu.nvidiaBusId;
      };

      # Use the stable version of the Nvidia driver.
      package = config.boot.kernelPackages.nvidiaPackages.stable;
    };
  };

  # Tell X11 and Wayland to load the Nvidia driver.
  services.xserver.videoDrivers = [ "nvidia" ];
}

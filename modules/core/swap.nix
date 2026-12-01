{ ... }:
{
  swapDevices = [
    {
      # Path to the regular swap file.
      device = "/var/swap/swapfile";

      # Lower priority than zram - only used when zram is full.
      priority = 10;
    }
  ];

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    priority = 100;
  };

  boot.kernel.sysctl = {
    # zram is much faster than disk, so swap to it eagerly instead of dropping file cache.
    "vm.swappiness" = 180;

    # zram has no seek cost; don't read ahead swap pages.
    "vm.page-cluster" = 0;

    # Keep directory/inode caches around longer (snappier file access).
    "vm.vfs_cache_pressure" = 50;

    # Start background writeback earlier to avoid stalls on large writes.
    "vm.dirty_background_ratio" = 5;
    "vm.dirty_ratio" = 10;
  };
}

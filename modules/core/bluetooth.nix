{ ... }:
{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        # Devices whose pairing key no longer matches (AirPods re-paired to a
        # phone, say) may pair again instead of failing with "Permission denied".
        JustWorksRepairing = "always";
        # Reconnect to known devices faster.
        FastConnectable = true;
      };
    };
  };
}

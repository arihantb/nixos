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
        # Without this BlueZ only bonds while a pairing agent is registered
        # (bluetoothctl registers one; the shell's Bluetooth menu does not), so
        # pairing from the bar failed or left the device unpaired.
        AlwaysPairable = true;
        # Reconnect to known devices faster.
        FastConnectable = true;
      };
    };
  };
}

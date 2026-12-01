{ ... }:
{
  security = {
    # Real-time scheduling for PipeWire.
    rtkit.enable = true;

    sudo.enable = true;

    # PAM integration for hyprlock.
    pam.services.hyprlock = { };
  };
}

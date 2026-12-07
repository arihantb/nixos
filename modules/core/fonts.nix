{ pkgs, ... }:
{
  # One font for the whole system: Maple Mono NF (with Nerd Font icons), at one
  # base size, 10.5 pt (14 px), everywhere text is set: GTK, the terminals,
  # VSCodium, the bars, launchers, notifications and lock screens. Apps that
  # ask fontconfig for sans, serif or monospace all get it too. Headings use
  # the same font, larger: see the type scale in the waifu shell's Theme.qml.
  fonts = {
    # Skip the large default font set.
    enableDefaultPackages = false;

    packages = with pkgs; [
      maple-mono.NF
      noto-fonts-color-emoji
    ];

    fontconfig.defaultFonts = {
      monospace = [ "Maple Mono NF" ];
      sansSerif = [ "Maple Mono NF" ];
      serif = [ "Maple Mono NF" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };
}

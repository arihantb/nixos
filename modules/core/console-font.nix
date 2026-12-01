{ pkgs, ... }:
let
  size = 16; # pixels per em

  font =
    pkgs.runCommand "jetbrains-mono-console"
      {
        nativeBuildInputs = [
          pkgs.otf2bdf
          pkgs.bdf2psf
        ];
      }
      ''
        # otf2bdf returns a glyph count as its exit status.
        otf2bdf -p ${toString size} -r 72 -o font.bdf \
          ${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf || true
        test -s font.bdf

        # bdf2psf wants the exact cell width, in tenths of a pixel.
        width=$(awk '/^ENCODING 65$/ { c = 1 } c && /^DWIDTH/ { print $2; exit }' font.bdf)
        sed -i "s/^AVERAGE_WIDTH .*/AVERAGE_WIDTH ''${width}0/" font.bdf
        grep -E '^(FONTBOUNDINGBOX|AVERAGE_WIDTH|FONT_ASCENT|FONT_DESCENT)' font.bdf

        data=${pkgs.bdf2psf}/share/bdf2psf
        mkdir -p $out/share/consolefonts
        # 256 glyphs: with 512 the console loses its bright colours.
        bdf2psf --fb font.bdf $data/standard.equivalents \
          $data/ascii.set+$data/linux.set 256 \
          $out/share/consolefonts/jetbrains-mono.psfu
      '';
in
{
  console.font = "${font}/share/consolefonts/jetbrains-mono.psfu";
}

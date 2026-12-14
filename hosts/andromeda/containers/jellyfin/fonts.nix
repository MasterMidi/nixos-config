{ pkgs, ... }:
let

  subtitle-fonts = pkgs.stdenv.mkDerivation {
    name = "subtitle-fonts";
    version = "1.0";

    src = ./fonts;

    buildPhase = "true";

    installPhase = ''
      mkdir -p $out/share/fonts/truetype
      mkdir -p $out/share/fonts/opentype

      # Copy TTF fonts
      find . -name "*.ttf" -o -name "*.TTF" -exec cp {} $out/share/fonts/truetype/ \;

      # Copy OTF fonts
      find . -name "*.otf" -o -name "*.OTF" -exec cp {} $out/share/fonts/opentype/ \;
    '';
  };
in
{
  fonts = {
    fontDir.enable = true;
    enableDefaultPackages = true;

    packages = with pkgs; [
      subtitle-fonts

      google-fonts

      noto-fonts

      liberation_ttf
    ];
  };
}

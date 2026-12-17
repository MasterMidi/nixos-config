{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  nodejs,
}:
let
  version = "1.0.5";
in
stdenv.mkDerivation {
  pname = "modern-web-guidance";
  inherit version;

  src = fetchurl {
    url = "https://registry.npmjs.org/modern-web-guidance/-/modern-web-guidance-${version}.tgz";
    hash = "sha256-0KoZTQdCrFZJo3St70J/BaLPrCkPgB6dToyEyt9Tp1Q=";
  };

  sourceRoot = "package";

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/skills/googlechrome"
    cp -r skills/modern-web-guidance "$out/share/skills/googlechrome/"

    mkdir -p "$out/bin"
    makeWrapper "${nodejs}/bin/node" "$out/bin/modern-web-guidance" \
      --add-flags "$out/share/skills/googlechrome/modern-web-guidance/modern-web.mjs"

    runHook postInstall
  '';

  meta = {
    description = "Modern web development guidance skill and CLI for coding agents";
    homepage = "https://github.com/GoogleChrome/modern-web-guidance";
    license = lib.licenses.asl20;
    mainProgram = "modern-web-guidance";
    platforms = lib.platforms.linux;
  };
}

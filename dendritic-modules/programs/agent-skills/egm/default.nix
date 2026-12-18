{
  lib,
  stdenv,
  fetchFromGitHub,
}:
let
  version = "0.2.0";
in
stdenv.mkDerivation {
  pname = "egm";
  inherit version;

  src = fetchFromGitHub {
    owner = "google";
    repo = "elephant-goldfish-model";
    rev = "v${version}";
    hash = "sha256-1aKNiGSUN7Wy3kS+dielXvc8RBr+jOMD320lHbF6PXk=";
  };

  # Upstream's documented runtime bundle ("Install the whole plugin"):
  # skills read ../../agents and ../../resources at run time, so the
  # personas, standards, and harness docs must ship beside skills/.
  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -R plugin.json README.md LICENSE skills agents resources docs assets "$out/"

    runHook postInstall
  '';

  meta = {
    description = "Elephant-Goldfish Model: design and review skills with fresh-context sub-agents";
    homepage = "https://egm.dev";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
  };
}

{
  lib,
  stdenv,
  fetchFromGitHub,
}:
let
  # Upstream tags no releases; pin the exact commit and its date.
  rev = "8bc2f5610d3843b3ffa31a142effe6b6337fef3c";
in
stdenv.mkDerivation {
  pname = "icm-architect";
  version = "0-unstable-2026-10-23";

  src = fetchFromGitHub {
    owner = "RinDig";
    repo = "icm-architect";
    inherit rev;
    hash = "sha256-cWdUgG8R+b+eanioSQ1Ovf+i4YEwimegqGHUPC3TMkE=";
  };

  installPhase = ''
    runHook preInstall

    # The repo root is the skill directory itself: SKILL.md references
    # assets/, references/ and scripts/ by relative path, so the whole
    # tree is installed as-is under the share/skills/<base>/<skill>/
    # layout agents.skills.packages installs from. The scripts are
    # standard-library Python meant to be copied into a workspace's
    # _tools/, not run from the store, so no wrapper is needed.
    mkdir -p "$out/share/skills/icm/icm-architect"
    cp -r ./. "$out/share/skills/icm/icm-architect/"

    runHook postInstall
  '';

  meta = {
    description = "ICM Architect skill: build workspaces where folder structure is the agent architecture (Interpretable Context Methodology)";
    homepage = "https://github.com/RinDig/icm-architect";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}

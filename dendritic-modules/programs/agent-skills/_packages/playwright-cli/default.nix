{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
  jq,
  playwright,
  withFirefox ? false,
  withWebkit ? false,
}:
let
  version = "0.1.26";

  components = playwright.passthru.components;
in
buildNpmPackage {
  pname = "playwright-cli";
  inherit version;

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "playwright-cli";
    rev = "v${version}";
    hash = "sha256-QU3fsjBJeyiLiOxK/AukHuSJ+rc6Bd8ww7T2bN+8rLc=";
  };

  npmDepsHash = "sha256-w8pdZyJ3LOghb/ddl1vQs1T3UwaOi4qXKCROsRON2sY=";

  dontNpmBuild = true;

  nativeBuildInputs = [
    jq
    makeWrapper
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/node_modules/playwright-cli"
    cp -r node_modules package.json playwright-cli.js skillCheck.js \
      "$out/lib/node_modules/playwright-cli/"
    rm -rf "$out/lib/node_modules/playwright-cli/node_modules/@playwright/test" \
      "$out/lib/node_modules/playwright-cli/node_modules/@types" \
      "$out/lib/node_modules/playwright-cli/node_modules/.bin"

    local coreDir="$out/lib/node_modules/playwright-cli/node_modules/playwright-core"
    # Drop per-platform revision overrides (same jq dance as nixpkgs' own
    # playwright packaging) so the registry always uses the top-level
    # revisions linked below.
    jq 'del(.browsers[].revisionOverrides)' "$coreDir/browsers.json" \
      > "$coreDir/browsers.json.tmp"
    mv "$coreDir/browsers.json.tmp" "$coreDir/browsers.json"

    local chromiumBrowser="${components.chromium}"
    local chromiumHeadlessShellBrowser="${components.chromium-headless-shell}"
    local ffmpegBrowser="${components.ffmpeg}"
    local firefoxBrowser="${lib.optionalString withFirefox components.firefox}"
    local webkitBrowser="${lib.optionalString withWebkit components.webkit}"

    mkdir -p "$out/browsers"
    while IFS='|' read -r name revision; do
      local target=""
      case "$name" in
        chromium) target="$chromiumBrowser" ;;
        chromium-headless-shell) target="$chromiumHeadlessShellBrowser" ;;
        ffmpeg) target="$ffmpegBrowser" ;;
        firefox) target="$firefoxBrowser" ;;
        webkit) target="$webkitBrowser" ;;
      esac
      if [ -n "$target" ]; then
        ln -s "$target" "$out/browsers/''${name//-/_}-$revision"
      fi
    done < <(jq -r '.browsers[] | "\(.name)|\(.revision)"' "$coreDir/browsers.json")

    mkdir -p "$out/bin"
    makeWrapper "${nodejs}/bin/node" "$out/bin/playwright-cli" \
      --add-flags "$out/lib/node_modules/playwright-cli/playwright-cli.js" \
      --set-default PLAYWRIGHT_BROWSERS_PATH "$out/browsers" \
      --set-default PLAYWRIGHT_MCP_BROWSER chromium \
      --set-default NO_UPDATE_NOTIFIER 1

    # Ship the skill the bundled playwright-core carries, under the
    # share/skills/<base>/<skill>/ layout agents.skills.packages installs
    # from. It is byte-identical to the copy the CLI's skill-check compares
    # local installs against, and bumping the package updates skill and CLI
    # together.
    mkdir -p "$out/share/skills/playwright"
    cp -r node_modules/playwright-core/lib/tools/skills/playwright-cli \
      "$out/share/skills/playwright/"

    runHook postInstall
  '';

  meta = {
    description = "Playwright CLI for coding agents, with nixpkgs-provided browsers";
    homepage = "https://github.com/microsoft/playwright-cli";
    license = lib.licenses.asl20;
    mainProgram = "playwright-cli";
    platforms = lib.platforms.linux;
  };
}

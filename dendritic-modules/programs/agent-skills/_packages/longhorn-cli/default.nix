{
  lib,
  buildGoModule,
  curl,
  fetchFromGitHub,
  gnugrep,
  gnused,
  jq,
  writeShellScriptBin,
}:
let
  version = "1.13.0";
in
buildGoModule {
  pname = "longhorn-cli";
  inherit version;

  src = fetchFromGitHub {
    owner = "longhorn";
    repo = "cli";
    rev = "v${version}";
    hash = "sha256-P2n6u8WHYkFfuzBLCUm6bt6PZmmYul4QpAvCcG24x9s=";
  };

  # Upstream ships a complete vendor/ tree and builds with -mod=vendor.
  vendorHash = null;

  subPackages = [
    "cmd/remote"
    "cmd/local"
  ];

  # meta.Version also selects the default longhornctl-local image
  # (longhornio/longhorn-cli:v${version}); BuildDate is pinned to the
  # tag's release date for reproducibility.
  ldflags = [
    "-s"
    "-w"
    "-X github.com/longhorn/cli/meta.Version=v${version}"
    "-X github.com/longhorn/cli/meta.GitCommit=93bf24aeb81960d5eebd553a2ef6c990d22e3ddf"
    "-X github.com/longhorn/cli/meta.BuildDate=2026-09-29T09:15:52Z"
  ];

  postInstall = ''
    mv "$out/bin/remote" "$out/bin/longhornctl"
    mv "$out/bin/local" "$out/bin/longhornctl-local"

    # Ship the skill under the share/skills/<base>/<skill>/ layout
    # agents.skills.packages installs from. SKILL.md is authored next
    # to this derivation; references/ is the upstream cobra-generated
    # command documentation, so bumping the package updates skill,
    # references, and CLI together. Copy the skill contents rather than
    # the ${./skill} store path itself: it is read-only, and a direct
    # `cp -r` would leave no room for references/.
    mkdir -p "$out/share/skills/longhorn/longhorn-cli"
    cp -r ${./skill}/. "$out/share/skills/longhorn/longhorn-cli/"
    cp -r docs "$out/share/skills/longhorn/longhorn-cli/references"
  '';

  passthru.updateScript = writeShellScriptBin "longhorn-cli-update-script" ''
    set -euo pipefail
    export PATH="${
      lib.makeBinPath [
        curl
        gnugrep
        gnused
        jq
      ]
    }:$PATH"

    file="''${1:-$PWD/default.nix}"
    grep -q 'pname = "longhorn-cli"' "$file" || {
      echo "usage: nix run .#longhorn-cli.updateScript -- <dendritic-modules/programs/agent-skills/_packages/longhorn-cli/default.nix>" >&2
      exit 1
    }
    command -v nix >/dev/null || {
      echo "nix CLI not on PATH" >&2
      exit 1
    }

    api=https://api.github.com/repos/longhorn/cli
    release="$(curl -fsSL "$api/releases/latest")"
    tag="$(jq -r .tag_name <<<"$release")"
    case "$tag" in
      v[0-9]*.[0-9]*.[0-9]*) ;;
      *) echo "unexpected tag from GitHub: $tag" >&2; exit 1 ;;
    esac
    version="''${tag#v}"
    buildDate="$(jq -r .published_at <<<"$release")"
    case "$buildDate" in
      *T*Z) ;;
      *) echo "unexpected published_at from GitHub: $buildDate" >&2; exit 1 ;;
    esac

    ref="$(curl -fsSL "$api/git/ref/tags/$tag")"
    commit="$(jq -r .object.sha <<<"$ref")"
    if [ "$(jq -r .object.type <<<"$ref")" = tag ]; then
      commit="$(curl -fsSL "$api/git/tags/$commit" | jq -r .object.sha)"
    fi

    hash="$(nix-prefetch-url --unpack "https://github.com/longhorn/cli/archive/$tag.tar.gz")"
    hash="$(nix hash convert --hash-algo sha256 --to sri "$hash")"

    sed -i \
      -e "s|^  version = \".*\";|  version = \"$version\";|" \
      -e "s|hash = \"sha256-[^\"]*\";|hash = \"$hash\";|" \
      -e "/ldflags = \[/,/\];/ s|meta\.GitCommit=[0-9a-f]*|meta.GitCommit=$commit|" \
      -e "/ldflags = \[/,/\];/ s|meta\.BuildDate=[^\"]*|meta.BuildDate=$buildDate|" \
      "$file"
    grep -q "meta.GitCommit=$commit" "$file" || {
      echo "failed to rewrite $file" >&2
      exit 1
    }

    echo "$file: $tag (commit $commit, buildDate $buildDate)"
  '';

  meta = {
    description = "Longhorn CLI (longhornctl) for preflighting, operating and troubleshooting Longhorn";
    homepage = "https://github.com/longhorn/cli";
    license = lib.licenses.asl20;
    mainProgram = "longhornctl";
    platforms = lib.platforms.linux;
  };
}

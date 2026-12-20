{ config, pkgs, ... }:
let
  # ncps (0.10.1) parses uploaded narinfos with go-nix's strict parser, which
  # rejects the `Provenance:` key Determinate Nix emits whenever the
  # `provenance` experimental feature is enabled (HTTP 500, "unknown key
  # Provenance"). determinate-nixd force-enables `provenance` (and `cnsa`) in
  # the `extra-experimental-features` line it writes *after* the
  # `!include nix.custom.conf` in /etc/nix/nix.conf, so no NixOS-side setting
  # can turn it off. But NarInfo::to_string renders the `Provenance:` key only
  # when the *client* process has the feature enabled (Determinate nix-src,
  # src/libstore/nar-info.cc), so run the upload client with this isolated
  # config: the daemon still records provenance locally, only the narinfos
  # we push to the fleet cache stay vanilla.
  uploadConfDir = pkgs.writeTextDir "nix.conf" ''
    experimental-features = nix-command flakes
  '';
in
{
  nix.settings.post-build-hook = toString (
    pkgs.writeShellScript "ncps-enqueue" ''
      set +e
      (
        set -e
        umask 077
        ${pkgs.coreutils}/bin/mkdir -p /var/lib/ncps-upload
        tmp=$(${pkgs.coreutils}/bin/mktemp /var/lib/ncps-upload/upload.XXXXXX)
        trap '${pkgs.coreutils}/bin/rm -f -- "$tmp"' EXIT
        printf '%s\n' "$OUT_PATHS" > "$tmp"
        ${pkgs.coreutils}/bin/mv -- "$tmp" "$tmp.paths"
        trap - EXIT
      )
      exit 0
    ''
  );

  systemd.services.ncps-upload = {
    description = "Upload queued Nix store paths to the fleet cache";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    serviceConfig = {
      StateDirectory = "ncps-upload";
      StateDirectoryMode = "0700";
      Restart = "always";
      RestartSec = "5s";
      Nice = 19;
      CPUSchedulingPolicy = "idle";
      IOSchedulingClass = "idle";
    };

    path = [ pkgs.coreutils ];

    # the isolated NIX_CONF_DIR above — see uploadConfDir
    environment.NIX_CONF_DIR = "${uploadConfDir}";

    script = ''
      set -eu

      while true; do
        for job in /var/lib/ncps-upload/*.paths; do
          [ -f "$job" ] || continue
          if paths=$(${pkgs.coreutils}/bin/cat "$job"); then
            :
          else
            echo "ncps-upload: cannot read $job; moving it to dead-letter" >&2
            ${pkgs.coreutils}/bin/mv -- "$job" "$job.failed"
            continue
          fi
          if [ -z "$paths" ]; then
            ${pkgs.coreutils}/bin/rm -f -- "$job"
            continue
          fi
          # OUT_PATHS is space-separated; disable globbing only for it.
          if (
            set -f
            exec ${config.nix.package}/bin/nix copy --to http://andromeda:8501/upload $paths
          ); then
            ${pkgs.coreutils}/bin/rm -f -- "$job"
          else
            echo "ncps-upload: upload failed; moving $job to dead-letter" >&2
            ${pkgs.coreutils}/bin/mv -- "$job" "$job.failed"
          fi
        done
        ${pkgs.coreutils}/bin/sleep 2
      done
    '';
  };
}

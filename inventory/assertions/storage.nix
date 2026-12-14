# Invariants for data/storage.nix: Hetzner derives the SFTP hostname from
# the sub-account username, so the two must match.
{ config, ... }:
let
  lib = import ../lib.nix;

  check = lib.check;

  subs = builtins.map (n: {
    name = n;
    inherit (config.storage.storageBox.subaccounts.${n}) fqdn username;
  }) (builtins.attrNames config.storage.storageBox.subaccounts);

  consistencyAssertions = builtins.concatLists (
    builtins.map (
      s:
      check (s.fqdn == "${s.username}.your-storagebox.de")
        "storage.storageBox.subaccounts.${s.name}: fqdn '${s.fqdn}' does not match username '${s.username}' (expected \${username}.your-storagebox.de)"
    ) subs
  );

  dupUserAssertions =
    builtins.map
      (d: {
        assertion = false;
        message = "duplicate storage username '${d.value}' for ${builtins.concatStringsSep " and " d.names}";
      })
      (
        lib.dupEntries (
          builtins.map (s: {
            name = s.name;
            value = s.username;
          }) subs
        )
      );
in
{
  config.assertions = consistencyAssertions ++ dupUserAssertions;
}

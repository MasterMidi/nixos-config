# sops creation_rules matching

Lessons from verifying sops file renames in the nixos-config repo (2026-12-25, security-patch pass 3).

- `creation_rules` `path_regex` entries are **unanchored** (re.search semantics, not full-match): a rule like `secrets/.*\.(yaml|env)$` matches ANY path *containing* `secrets/`, e.g. `dendritic-modules/secrets/secrets.yaml` or `hosts/x/secrets/secrets.yaml`, not just top-level `secrets/...`.
- Rules are **first-match-wins** in file order, so a broad early rule can shadow the rule you intended; a path can also match a later broad rule you forgot about.
- Before assuming which key group encrypts a file, compute the actual first matching rule (parse the path_regex list and re.search each in order) — do not eyeball it.
- Renaming a sops file within the same suffix family (`.yaml` → `.sops.yaml`) does not change decryption (keys live in the file metadata) and does not change key coverage as long as the same creation rule matches before and after — verify both, e.g. `sops -d <file> > /dev/null` (rc only, never print values).
- When a repo's rules rely on unanchored matching, prefer anchored regexes (`^...$`) for new rules to avoid surprise matches.

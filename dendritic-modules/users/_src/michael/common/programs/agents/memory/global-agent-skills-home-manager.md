# Installing agent skills globally (all agents, all hosts)

Michael's fleet deploys agent skills via home-manager, never by copying
files into place:

- `~/.agents/skills/` is a read-only Nix-store symlink managed by Home
  Manager's `agents.skills` module, so in-place installs are impossible
  and would be overwritten on the next switch anyway. Vibe, OpenCode and
  Zed all read skills from there, making it the single global install
  point ("install globally for all agents" = land it there via HM).
- To add a skill globally, edit the nixos-config repo (`/etc/nixos`):
  third-party skills are packaged under
  `dendritic-modules/programs/agent-skills/_packages/<name>/default.nix`
  (pinned `fetchFromGitHub` rev + hash, installed to
  `share/skills/<base>/<skill>/`) and registered in
  `agent-skills.nix` (overlay, perSystem package,
  `agents.skills.packages`). In-house skills are vendored as sibling
  directories and registered under `agents.skills.skills`.
- A skill whose SKILL.md references support files by relative path
  (references/, assets/, scripts/) must ship as one whole directory;
  never reshape it into a single SKILL.md.
- Workflow: `jj st` first (snapshot so the flake sees new files),
  `nix build .#<pkg>`, `nixos-rebuild dry-build --flake .#<host>`,
  show the diff and wait for approval, then
  `sudo nixos-rebuild switch --flake .#<host>`. Hosts importing
  `homeModules.agent-skills` pick the skill up on their next rebuild;
  a running Vibe session may need `/reload` to see it.

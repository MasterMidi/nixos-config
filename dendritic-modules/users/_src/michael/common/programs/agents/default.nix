{
  config,
  lib,
  ...
}:
let
  canonical = "${config.home.homeDirectory}/.config/agents/AGENTS.md";

  # The live memory directory lives in the repo checkout so runtime writes
  # are versioned by jj and survive across machines. This requires the
  # checkout to exist at /etc/nixos on every host applying this module.
  repoMemory = "/etc/nixos/dendritic-modules/users/_src/michael/common/programs/agents/memory";
in
{
  # Static, store-managed canonical file (edits happen in this repo)
  xdg.configFile."agents/AGENTS.md".source = ./AGENTS.md;

  # Bridges: out-of-store symlinks to the live canonical file
  xdg.configFile."opencode/AGENTS.md".source = config.lib.file.mkOutOfStoreSymlink canonical;
  xdg.configFile."zed/AGENTS.md".source = config.lib.file.mkOutOfStoreSymlink canonical;
  home.file.".vibe/AGENTS.md".source = config.lib.file.mkOutOfStoreSymlink canonical;

  # Runtime-writable memory: symlinked into the repo checkout, so lessons
  # written by agents feed back into version control
  xdg.configFile."agents/memory".source = config.lib.file.mkOutOfStoreSymlink repoMemory;
}

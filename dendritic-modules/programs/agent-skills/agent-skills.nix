{ self, ... }:
{
  flake.homeModules.agent-skills = {
    agents.skills.skills.no-comments.source = ./no-comments;
  };
}

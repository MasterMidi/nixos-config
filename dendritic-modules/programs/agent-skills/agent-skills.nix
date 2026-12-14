{ self, ... }:
{
  flake.homeModules.agent-skills = {
    agents.skills.skills.no-comments.source = ./no-comments;
    agents.skills.skills.commit-message.source = ./commit-message;
  };
}

# Michael's graphical home-manager programs (rofi, waybar, kitty, ...).
# Layered on top of users-michael-common.
{ ... }:
{
  flake.nixosModules.users-michael-graphical = ./_src/michael/graphical;
}

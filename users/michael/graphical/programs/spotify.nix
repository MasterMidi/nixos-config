{
  pkgs,
  inputs,
  ...
}:
let
  # spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.system};
in
{
  # imports = [inputs.spicetify-nix.homeManagerModules.default];

  home.packages = with pkgs; [

  ];

  # programs.spicetify = {

  #   theme = spicePkgs.themes.onepunch;

  #   enabledExtensions = with spicePkgs.extensions; [

}

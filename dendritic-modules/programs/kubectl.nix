{ ... }:
{
  flake.homeModules.kubectl =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.kubectl;
      yamlFormat = pkgs.formats.yaml { };
    in
    {
      options.programs.kubectl = {
        enable = lib.mkEnableOption "kubectl";
        settings = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
          description = "kubectl configuration written to a file in the Nix store and referenced via KUBECONFIG.";
        };
        kubeconfig = lib.mkOption {
          type = lib.types.str;
          default = "${yamlFormat.generate "kubectl-config" cfg.settings}";
          defaultText = lib.literalExpression ''"''${(pkgs.formats.yaml { }).generate "kubectl-config" config.programs.kubectl.settings}"'';
          description = "The kubeconfig path or colon-separated paths to use for KUBECONFIG.";
        };
      };

      config = lib.mkIf cfg.enable {
        home.packages = [ pkgs.kubectl ];

        home.sessionVariables.KUBECONFIG = cfg.kubeconfig;
      };
    };
}

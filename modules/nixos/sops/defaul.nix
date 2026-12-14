{
  lib,
  pkgs,
  config,
  ...
}:

let
  # A helper to easily access the sops templates configuration.
  cfg = config.sops.templates;
in
{

  # existing `sops.templates.<name>` submodule.
  options.sops.templates = lib.mapAttrs (
    _: template: {

      attrSet = lib.mkOption {
        type = lib.types.nullOr lib.types.attrs;
        default = null;
        description = lib.mdDoc ''
          An attribute set holding the data for the template.
          This will be passed to the `toFile` function to generate the final file content.
          This option cannot be used at the same time as `content` or `path`.
        '';
      };

      toFile = lib.mkOption {

        type = lib.types.nullOr (lib.types.functionTo lib.types.package);
        default = null;
        description = lib.mdDoc ''
          A function that takes `attrSet` and returns a file derivation.
          The function receives the `attrSet` option as its only argument.
          This is commonly used with Nixpkgs' format generators, like `pkgs.formats.json.generate`.
        '';
        example = lib.literalExpression ''
          data: pkgs.formats.toml.generate "config.toml" data
        '';
      };

      config = lib.mkIf (template.attrSet != null) {
        assertions = [
          {
            assertion = template.toFile != null;
            message = "When using `attrSet`, the `toFile` option must also be defined for sops.templates.${template.name}.";
          }
          {
            assertion = template.content == null;
            message = "`attrSet` cannot be used with `content` for sops.templates.${template.name}.";
          }

          # and sops-nix already asserts that `content` and `path` cannot co-exist.
        ];
      };
    }
  );

  # This block generates the configuration. It iterates over all defined sops templates.

  config = lib.mkMerge [
    (lib.mapAttrs' (
      name: template:

      lib.nameValuePair "sops" {
        templates."${name}" = lib.mkIf (template.attrSet != null && template.toFile != null) {

          # sops-nix will then use this generated content for the final secret file.
          file = template.toFile template.attrSet;
        };
      }
    ) cfg)
  ];
}

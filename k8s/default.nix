{
  inputs,
  self,
  ...
}:
{
  perSystem =
    { pkgs, lib, ... }:
    let
      eknBuild = import inputs.easykubenix {
        inherit pkgs;
        specialArgs.inventory = self.inventory;
        modules = [ ./cluster.nix ];
      };
      validateScript = pkgs.writeShellScriptBin "validate" ''
        exec ${lib.getExe eknBuild.validationScript} "$@"
      '';
      deployScript = pkgs.writeShellScriptBin "deploy-safe" ''
        set -e # Exit immediately if validation fails

        echo "🔍 Starting Pre-flight Validation..."
        ${lib.getExe eknBuild.validationScript}

        echo "✅ Validation successful!"
        echo "🚀 Starting Deployment..."
        exec ${lib.getExe eknBuild.deploymentScript} "$@"
      '';
    in
    {
      packages.k8s-manifests = eknBuild.manifestYAMLFile;

      apps.validate = {
        type = "app";
        program = lib.getExe validateScript;
      };

      apps.deploy = {
        type = "app";
        program = lib.getExe deployScript;
      };
    };
}

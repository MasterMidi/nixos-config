{ self, ... }:
{
  imports = [
    self.nixosModules.development
  ];

  development = {
    android = {
      enable = true;
    };
  };
}

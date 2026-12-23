{
  zenith = {
    system = "x86_64-linux";
    systems = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    maxJobs = 8;
    speedFactor = 3;
    supportedFeatures = [
      "nixos-test"
      "benchmark"
      "big-parallel"
      "kvm"
    ];
    hostPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPaWfWIo7owJ4t3ULphRd/cljzXVPW0v8/tpxjr528Yw";
  };
  andromeda = {
    system = "x86_64-linux";
    systems = [ "x86_64-linux" ];
    maxJobs = 4;
    speedFactor = 2;
    supportedFeatures = [
      "nixos-test"
      "benchmark"
      "big-parallel"
      "kvm"
    ];
    hostPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIJqOGxNNeYSYMG3q3wT5+6OQP44XxREWwvBPvdcs5aw";
  };
}

{ self, inputs, ... }: {
  flake.nixosModules.harbor = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [ self.packages.${system}.harbor ];
  };

  perSystem = { pkgs, ... }: {
    packages.harbor = inputs.harbor.packages.${pkgs.stdenv.hostPlatform.system}.default;
  };
}

{ inputs, ... }:
{
  flake.modules.homeManager.magpie =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      magpie = pkgs.callPackage "${inputs.magpie}/nix/package.nix" {
        sources = builtins.fromJSON (builtins.readFile "${inputs.magpie}/nix/sources.json");
        cli = true;
      };
    in
    {
      home.packages = [ magpie ];

      systemd.user.services.magpie = {
        Unit.Description = "Magpie local model gateway";
        Service = {
          Type = "simple";
          ExecStart = "${magpie}/bin/magpie serve --web";
          Environment = [
            "MAGPIE_ADDR=127.0.0.1:3425"
            "PATH=${
              lib.makeBinPath [
                pkgs.omp
                pkgs.coreutils
              ]
            }:${config.home.homeDirectory}/.nix-profile/bin:/etc/profiles/per-user/${config.home.username}/bin:/run/current-system/sw/bin"
          ];
          Restart = "on-failure";
          RestartSec = 5;
          UMask = "0077";
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
}

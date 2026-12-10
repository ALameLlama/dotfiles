{ inputs, ... }:
{
  flake.modules.homeManager.omp =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      config.home.packages = [ pkgs.omp ];

      config.home.activation.seedOmpMarketplaces = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        if [ ! -e "$HOME/.omp/marketplaces.json" ]; then
          run ${pkgs.coreutils}/bin/install -Dm600 ${./marketplaces.json} "$HOME/.omp/marketplaces.json"
        fi
      '';

      config.home.file = {
        ".omp/agent/skills/simple-english".source = "${inputs.simple-english}/skills/simple-english";
        ".omp/config.yml".source =
          config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/modules/programs/omp/config.yml";
        ".omp/agent/config.yml".source =
          config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/modules/programs/omp/config.yml";
      };
    };
}

{ inputs, ... }:
{
  flake.nixosModules.crush = { config, lib, ... }: {
    imports = with inputs; [
      charmbracelet.nixosModules.crush
    ];

    programs.crush = {
      enable = true;
      settings = {
        options = {
          disable_metrics = true;
          tui.transparent = true;
        };

        providers.llama-cpp = lib.mkIf (config.dotfiles.ai.allow-local) {
          id = "llama-cpp";
          name = "llama.cpp (Local)";
          type = "llamacpp";
          base_url = "http://127.0.0.1:11433";
        };
      };
    };
  };
}

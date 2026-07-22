{ ... }: {
  flake.nixosModules.llama-cpp =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.dotfiles.ai.llama;
      modelBaseDir = "/data/services/models";
      llamaModelPath = "${modelBaseDir}/${cfg.model}";
      llamaMmprojPath = "${modelBaseDir}/${cfg.mmproj}";

      nGPULayers = 99;
      threads = 12;
      threadsBatch = 12;
      batchSize = 512;
      ubatchSize = 216;
      modelTemp = 0.6;
      modelTopK = 20;
      modelTopP = 0.95;
      flashAttn = true;
      idleTimeout = 15 * 60; # Stop llama-server after 15min of inactivity

      llamaOnDemand = pkgs.writeText "llama-on-demand.py" (
        builtins.replaceStrings
          [
            "@MODEL_ID@"
            "@MODEL_NAME@"
            "@MODEL_CONTEXT@"
            "@IDLE_TIMEOUT@"
            "@LLAMA_SERVER@"
            "@MODEL_PATH@"
            "@MMPROJ_PATH@"
            "@N_GPU_LAYERS@"
            "@THREADS@"
            "@THREADS_BATCH@"
            "@BATCH_SIZE@"
            "@UBATCH_SIZE@"
            "@FLASH_ATTN@"
            "@MODEL_TEMP@"
            "@MODEL_TOP_K@"
            "@MODEL_TOP_P@"
          ]
          [
            cfg.model
            cfg.model
            (toString cfg.ctx-size)
            (toString idleTimeout)
            "${pkgs.llama-cpp-vulkan}/bin/llama-server"
            llamaModelPath
            llamaMmprojPath
            (toString nGPULayers)
            (toString threads)
            (toString threadsBatch)
            (toString batchSize)
            (toString ubatchSize)
            (toString flashAttn)
            (toString modelTemp)
            (toString modelTopK)
            (toString modelTopP)
          ]
          (builtins.readFile ./llama-on-demand.py)
      );
    in
    {
      config = lib.mkIf config.dotfiles.ai.allow-local {
        systemd.services.llama-cpp = {
          description = "On-demand llama.cpp HTTP proxy";
          wantedBy = [ "multi-user.target" ];
          after = [ "network.target" ];

          serviceConfig = {
            ExecStart = "${pkgs.python3}/bin/python3 ${llamaOnDemand}";

            Restart = "on-failure";
            RestartSec = 5;

            User = "llama";
            Group = "llama";

            NoNewPrivileges = true;
            PrivateTmp = true;

            ReadOnlyPaths = [ modelBaseDir ];
          };
        };

        users.groups.llama = { };
        users.users.llama = {
          isSystemUser = true;
          group = "llama";
        };
      };
    };
}

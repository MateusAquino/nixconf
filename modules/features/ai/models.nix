{ ... }:
{
  flake.nixosModules.models =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.dotfiles.ai.models;
      modelNames = builtins.attrNames cfg;
      modelBaseDir = "/data/services/models";
      configuredModels = lib.concatMapStringsSep " " lib.escapeShellArg modelNames;

      modelManagerScript = ''
        set -euo pipefail
        base_dir=${lib.escapeShellArg modelBaseDir}
        mkdir -p "$base_dir"
        echo "Reconciling models in $base_dir..."

        # Remove models which are no longer configured.

        for existing in "$base_dir"/*; do
          [ -e "$existing" ] || continue

          name="$(basename "$existing")"

          case " ${configuredModels} " in
            *" $name "*)
              echo "Keeping configured model: $name"
              ;;
            *)
              echo "Removing unmanaged model: $name"
              rm -rf -- "$existing"
              ;;
          esac
        done

        # Clone/update configured models.

        ${lib.concatMapStringsSep "\n" (
          name:
          let
            model = cfg.${name};
            url = model.url;
            dir = "${modelBaseDir}/${name}";
            files = lib.concatMapStringsSep "," lib.escapeShellArg model.files;
          in
          ''
            echo "==> Processing model: ${name}"
            echo "    Repository: ${url}"

            if [ -d ${lib.escapeShellArg "${dir}/.git"} ]; then
              echo "    Repository already exists; updating..."

              git -C ${lib.escapeShellArg dir} fetch --prune
              git -C ${lib.escapeShellArg dir} pull --ff-only
            else
              echo "    Cloning repository..."
              rm -rf -- ${lib.escapeShellArg dir}
              GIT_LFS_SKIP_SMUDGE=1 git clone ${lib.escapeShellArg url} ${lib.escapeShellArg dir}
            fi

            echo "    Fetching selected Git LFS objects..."
            git -C ${lib.escapeShellArg dir} lfs pull --include=${lib.escapeShellArg files}

            echo "    Selected files:"
            ${lib.concatMapStringsSep "\n" (file: "echo \"      ${file}\"") model.files}

            echo "    Done: ${name}"
          ''
        ) modelNames}

        echo "Model reconciliation complete."
      '';
    in
    {
      config = lib.mkIf (config.dotfiles.ai.allow-local) {
        systemd.services.download-models = {
          description = "Reconcile configured model repositories";
          wantedBy = [ "multi-user.target" ];
          before = [ "llama-cpp.service" ];

          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };

          path = [
            pkgs.git
            pkgs.git-lfs
          ];

          script = modelManagerScript;
        };
      };
    };
}

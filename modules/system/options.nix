{ lib, ... }: {
  # options.gpgSetup

  options = {
    dotfiles = {
      ai = {
        allow-local = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        models = lib.mkOption {
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                url = lib.mkOption {
                  type = lib.types.str;
                  description = "Git repository containing the model.";
                };

                files = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  description = "Files to fetch from Git LFS.";
                };
              };
            }
          );
          default = {
            qwen35-9b = {
              url = "https://huggingface.co/unsloth/Qwen3.5-9B-MTP-GGUF";
              files = [
                "Qwen3.5-9B-UD-Q4_K_XL.gguf"
                "mmproj-F16.gguf"
              ];
            };
          };
        };
        llama = {
          model = lib.mkOption {
            type = lib.types.str;
            default = "qwen35-9b/Qwen3.5-9B-UD-Q4_K_XL.gguf";
          };
          mmproj = lib.mkOption {
            type = lib.types.str;
            default = "qwen35-9b/mmproj-F16.gguf";
          };
          ctx-size = lib.mkOption {
            type = lib.types.int;
            default = 65536;
          };
        };
      };
    };

    normalUsers = lib.mkOption {
      type = lib.types.attrsOf lib.types.attrs;
      default = { };
      description = "A filtered attribute set containing only normal system users.";
    };

    normalUserNames = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "A list of names of normal system users.";
    };

    gitSetup = {
      user = {
        name = lib.mkOption {
          type = lib.types.str;
        };

        email = lib.mkOption {
          type = lib.types.str;
        };
      };
      signing = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };

        key = lib.mkOption {
          type = lib.types.str;
          default = "";
          description = "GPG key fingerprint, key ID, or UID email used for signing.";
        };
      };
    };

    nvidiaSetup = lib.mkOption {
      type = lib.types.bool;
    };

    display = {
      primary = lib.mkOption {
        type = lib.types.str;
        description = "Name of the primary monitor.";
      };

      isVM = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };

      monitors = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              width = lib.mkOption {
                type = lib.types.int;
              };

              height = lib.mkOption {
                type = lib.types.int;
              };

              intRefresh = lib.mkOption {
                type = lib.types.int;
              };

              floatRefresh = lib.mkOption {
                type = lib.types.float;
              };

              scale = lib.mkOption {
                type = lib.types.float;
                default = 1.0;
              };

              position = lib.mkOption {
                type = lib.types.nullOr (
                  lib.types.submodule {
                    options = {
                      x = lib.mkOption {
                        type = lib.types.int;
                        default = 0;
                      };

                      y = lib.mkOption {
                        type = lib.types.int;
                        default = 0;
                      };
                    };
                  }
                );

                default = null;
                description = ''
                  Position in logical pixels. When null, the compositor
                  automatically positions the monitor.
                '';
              };
            };
          }
        );

        default = { };
        description = "Monitor configuration, indexed by connector name.";
      };
    };
  };
}

{lib, ...}: {
  options.selfhosted.wireguard-confinement = with lib; let
    serviceOpts = {...}: {
      options = {
        enable = mkEnableOption "VPN confinement for this systemd service.";

        forwardPorts = mkOption {
          description = "List of forwarded ports from host to wireguard namespace.";
          default = [];
          example = [
            {
              hostPort = 8080;
              namespacePort = 80;
            }
          ];
          type = types.listOf (
            types.submodule {
              options = {
                hostPort = mkOption {
                  type = types.port;
                  description = "Source port of the external interface on host.";
                };
                namespacePort = mkOption {
                  type = types.nullOr types.port;
                  default = null;
                  description = "Target port of wireguard namespace.";
                };
              };
            }
          );
        };
      };
    };
  in {
    enable = mkEnableOption "wireguard split tunneling module";

    dns = mkOption {
      description = "The DNS server to use in the namespace.";
      type = types.str;
      example = "1.1.1.1";
    };

    fwMark = mkOption {
      description = "Mark all wireguard packets with this firewall mark.";
      type = types.str;
      default = "0x2ca3fe20";
      example = "0x12345678";
    };

    interfaceName = mkOption {
      description = "The name of the wireguard interface.";
      type = types.str;
      default = "wg0";
      example = "wg1";
    };

    ips = mkOption {
      description = "The IP addresses of the wireguard interface.";
      type = types.listOf types.str;
      example = ["192.168.2.1/24"];
    };

    namespaceName = mkOption {
      description = "The name of the isolated network namespace.";
      type = types.str;
      default = "wg";
      example = "mullvad";
    };

    privateKeyFile = mkOption {
      description = "The private key file.";
      type = types.str;
      example = "/private/wireguard_key";
    };

    server = mkOption {
      description = "The server (peer) configuration.";
      type = types.submodule {
        options = {
          endpoint = mkOption {
            description = "The address and port of the server.";
            type = types.str;
            example = "65.234.12.33:51820";
          };

          name = mkOption {
            description = "The name of the server used to derive the peer unit name.";
            type = types.nullOr types.str;
            example = "fr-par-wg-013";
          };

          publicKey = mkOption {
            description = "The base64 public key of the server.";
            type = types.singleLineStr;
            example = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=";
          };
        };
      };
    };

    services = mkOption {
      description = "List of services which should be confined.";
      default = {};
      example = {
        bitwarden = {
          enable = true;
          forwardPorts = [
            {
              hostPort = 8080;
              namespacePort = 80;
            }
          ];
        };
      };
      type = types.attrsOf (types.submodule serviceOpts);
    };
  };
}

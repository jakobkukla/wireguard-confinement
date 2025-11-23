{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.selfhosted.wireguard-confinement;
in {
  config = lib.mkIf cfg.enable (let
    namespace = cfg.namespaceName;
    wireguardServiceName = "wireguard-" + cfg.interfaceName;

    mkProxyUnitName = serviceName: hostPort: namespacePort: "proxy-to-${serviceName}-${hostPort}-${namespacePort}";
  in {
    systemd.services = lib.mkMerge [
      # Add systemd service to VPN confinement.
      (lib.mapAttrs (_: _: {
          after = ["${wireguardServiceName}.target"];
          bindsTo = ["${wireguardServiceName}.service"];

          serviceConfig = {
            NetworkNamespacePath = "/run/netns/${namespace}";

            InaccessiblePaths = [
              # TODO: Remove once https://github.com/NixOS/nixpkgs/issues/428554 is fixed.
              "/run/nscd"

              "/run/resolvconf"
            ];

            # This should fix the inode bind mount issues described in:
            # https://serverfault.com/questions/1094088/after-a-while-etc-resolv-conf-stops-using-etc-netns-x-resolv-conf
            BindReadOnlyPaths = [
              "/etc/netns/${namespace}/resolv.conf:/etc/resolv.conf:norbind"
            ];
          };
        })
        cfg.services)

      # Add proxy services for port forwarding.
      (lib.concatMapAttrs (serviceName: serviceCfg:
        lib.listToAttrs (lib.map (
            fp: let
              hostPort = toString fp.hostPort;
              namespacePort = toString fp.namespacePort;

              proxyUnitName = mkProxyUnitName serviceName hostPort namespacePort;
            in {
              name = proxyUnitName;
              value = {
                enable = true;
                description = "Proxy to ${serviceName} (${hostPort}:${namespacePort}) Daemon";
                requires = ["${serviceName}.service" "${proxyUnitName}.socket"];
                after = ["${serviceName}.service" "${proxyUnitName}.socket"];
                unitConfig.JoinsNamespaceOf = "${serviceName}.service";
                serviceConfig = {
                  Type = "notify";
                  ExecStart = "${pkgs.systemd}/lib/systemd/systemd-socket-proxyd 127.0.0.1:${namespacePort}";
                  PrivateTmp = true;
                  PrivateNetwork = true;
                };
              };
            }
          )
          serviceCfg.forwardPorts))
      cfg.services)
    ];

    # Add proxy sockets for port forwarding.
    systemd.sockets = lib.concatMapAttrs (serviceName: serviceCfg:
      lib.listToAttrs (lib.map (
          fp: let
            hostPort = toString fp.hostPort;
            namespacePort = toString fp.namespacePort;

            proxyUnitName = mkProxyUnitName serviceName hostPort namespacePort;
          in {
            name = proxyUnitName;
            value = {
              enable = true;
              description = "Socket for Proxy to ${serviceName} (${hostPort}:${namespacePort}) Daemon";
              listenStreams = [hostPort];
              wantedBy = ["sockets.target"];
            };
          }
        )
        serviceCfg.forwardPorts))
    cfg.services;
  });
}

{
  lib,
  pkgs,
  config,
  ...
}: let
  cfg = config.selfhosted.wireguard-confinement;
in {
  imports = [
    ./services.nix
    ./options.nix
  ];

  config = lib.mkIf cfg.enable (let
    wg-ruleset-conf = pkgs.writeText "wg-ruleset.conf" (import ./nftables.nix {inherit config;});
  in {
    # Set the DNS in namespace resolv.conf.
    # NOTE: This is not sufficient to prevent DNS leaks. Further hardening is required.
    # See https://serverfault.com/questions/1094088/after-a-while-etc-resolv-conf-stops-using-etc-netns-x-resolv-conf
    # Additionally, we harden DNS with nftables.
    environment.etc."netns/${cfg.namespaceName}/resolv.conf".text = "nameserver ${cfg.dns}";

    networking.wireguard = {
      enable = true;
      interfaces."${cfg.interfaceName}" = {
        inherit (cfg) ips fwMark privateKeyFile;

        interfaceNamespace = cfg.namespaceName;

        preSetup = ''
          # Create namespace.
          ${pkgs.iproute2}/bin/ip netns add ${cfg.namespaceName}

          # Setup nftables killswitch and DNS leak prevention.
          ${pkgs.iproute2}/bin/ip netns exec ${cfg.namespaceName} \
            ${pkgs.nftables}/bin/nft -f ${wg-ruleset-conf}
        '';

        postSetup = ''
          # Start the loopback device.
          ${pkgs.iproute2}/bin/ip -n ${cfg.namespaceName} link set lo up
        '';

        postShutdown = ''
          # Delete namespace.
          ${pkgs.iproute2}/bin/ip netns delete ${cfg.namespaceName}
        '';

        # Set fixed listen-port. Otherwise this would be set randomly.
        # FIXME: Do I want this for firewall reasons?
        listenPort = 51820;

        peers = [
          {
            inherit (cfg.server) endpoint name publicKey;

            allowedIPs = [
              "0.0.0.0/0"
              "::0/0"
            ];
          }
        ];
      };
    };
  });
}

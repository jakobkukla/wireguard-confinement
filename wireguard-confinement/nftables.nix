{config}: let
  cfg = config.selfhosted.wireguard-confinement;

  nftables-dns-set = ''
    set DNS_SERVICES {
      type inet_proto . inet_service
      elements = {
        udp . 53,
        tcp . 53,
      }
    }
  '';
in
  # TODO: communication with host (init namespace)
  # TODO: Migrate this to nix once `networking.nftables` has namespace support.
  # See https://github.com/NixOS/nixpkgs/issues/372414
  # NOTE: This currently only supports a single IPv4 DNS server.
  ''
    flush ruleset

    table ip nat {
      ${nftables-dns-set}

      chain output {
        type nat hook output priority dstnat; policy accept;

        # Reroute all IPv4 DNS requests to `${cfg.dns}`.
        meta l4proto . th dport @DNS_SERVICES dnat to ${cfg.dns}
      }
    }

    table inet filter {
      ${nftables-dns-set}

      chain input {
        type filter hook input priority filter; policy drop;

        # Accept local traffic (loopback).
        iif lo accept

        # Drop invalid connections.
        ct state invalid drop

        # Drop packets if daddr is not configured on interface.
        fib daddr . iif type != { local, broadcast, multicast } drop

        # Accept established connections.
        ct state { established, related } accept

        # Drop anything else.
      }

      chain forward {
        type filter hook forward priority filter; policy drop;
        # No forward.
      }

      chain dns {
        # Accept traffic for VPN DNS.
        ip daddr ${cfg.dns} accept

        # Drop and count all other DNS requests (including ipv6).
        counter drop
      }

      chain output {
        type filter hook output priority filter; policy drop;

        # Accept local traffic (loopback).
        oif lo accept

        # Handle DNS requests.
        meta l4proto . th dport @DNS_SERVICES jump dns

        # Accept if on the wireguard interface.
        oifname "${cfg.interfaceName}" accept

        # Accept if marked with `${cfg.fwMark}`.
        meta mark ${cfg.fwMark} accept

        # Reject anything else.
        reject
      }
    }
  ''

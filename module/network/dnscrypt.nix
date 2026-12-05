{ pkgs, ... }:
let
  # Both lists are hosts-format: "0.0.0.0 <domain>". awk keeps one record per
  # domain across both files, which also dedups the overlap between them.
  # The `$2 !~ /^[0-9.]+$/` guard drops stevenblack's bogus "0.0.0.0 0.0.0.0" line.
  blocklist = pkgs.runCommand "dnscrypt-blocklist" { } ''
    ${pkgs.gawk}/bin/awk '$1 == "0.0.0.0" && $2 !~ /^[0-9.]+$/ && !seen[$2]++ { print $2 }' \
      ${pkgs.unstable.pkgs.stevenblack-blocklist}/hosts ${./customblock} > $out
  '';
in
{
  services.dnscrypt-proxy = {
    enable = true;
    settings = {
      # Port 53 now that dnsmasq is gone: /etc/resolv.conf points at 127.0.0.1
      # and ::1. The service has CAP_NET_BIND_SERVICE.
      listen_addresses = [ "127.0.0.1:53" "[::1]:53" ];
      ipv6_servers = true;
      require_dnssec = true;

      sources.public-resolvers = {
        urls = [
          "https://raw.githubusercontent.com/DNSCrypt/dnscrypt-resolvers/master/v3/public-resolvers.md"
          "https://download.dnscrypt.info/resolvers-list/v3/public-resolvers.md"
        ];
        # Relative to the config file (/nix/store, read-only), so it must be
        # absolute. StateDirectory=dnscrypt-proxy provides the writable dir.
        cache_file = "/var/lib/dnscrypt-proxy/public-resolvers.md";
        minisign_key = "RWQf6LRCGA9i53mlYecO4IzT51TGPpvWucNSCh1CBM0QTaLn73Y7GFO3";
      };
      server_names = [
        "adguard-dns-unfiltered-ipv6"
        "adguard-dns-unfiltered"
      ];

      blocked_names.blocked_names_file = "${blocklist}";
      blocked_query_response = "refused";
    };
  };
}

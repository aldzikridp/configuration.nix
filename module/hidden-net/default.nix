{ config, ... }:
{
  services.i2pd = {
    enable = true;
    settings = {
      # i2pd 2.56 (NixOS 26.11) moved every former top-level option into the
      # free-form `settings` set; keys follow i2pd.conf verbatim.
      bandwidth = 1000;
      upnp.enabled = true;
      httpproxy.enabled = true;
      http.enabled = true;
      ipv6 = true;
      port = 17341;
    };
  };
}

{
  description = "AdGuard Home, network-wide ads and trackers blocking DNS server, as a stack for homelab-ngx";

  outputs = _: {
    nixosModules.default = import ./stack.nix;
  };
}

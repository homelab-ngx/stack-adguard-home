# stack-adguard-home

[AdGuard Home](https://adguard.com/adguard-home/overview.html), a network-wide
DNS server that blocks ads and trackers, as a stack for
[homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

Built from nixpkgs. AdGuard Home keeps its configuration in
`/var/lib/AdGuardHome/AdGuardHome.yaml` and its query logs, statistics and
downloaded filter lists under `/var/lib/AdGuardHome/data`. The integrated DHCP
server is turned off.

## DNS and ports

The host forwards DNS traffic on port 53 (UDP and TCP) to port 5300 inside the
stack, so the stack's own `systemd-resolved` stub listener stays free. Queries
from the LAN are always allowed. Tick VPN or Tailnet in `DNS_CLIENTS`, or add
addresses there, to let remote clients query it too.

Point your router's DHCP DNS setting or individual devices at the host's LAN
address on port 53 once you have verified AdGuard Home answers.

## Getting started

1. Add the stack: `homelab stacks add github:homelab-ngx/stack-adguard-home`,
   or Add stack on the dashboard's Stacks page.
2. Optionally set `DNS_CLIENTS` for clients on the VPN, the tailnet or other
   addresses.
3. Optionally set `ADMIN_PASSWORD` to choose the `admin` user's password.
4. Approve the grants and start the stack.
5. Open `https://dns.<your domain>` and sign in as `admin`.
6. Check that DNS answers from another machine on the LAN before pointing your
   router at it.

If `ADMIN_PASSWORD` is unset at the first start, the stack creates `admin` with
a random password and writes it to `/var/lib/AdGuardHome/first-admin-password`
in the stack. On the host, that file is
`/var/lib/homelab/appdata/stacks/adguard-home/root/var/lib/AdGuardHome/first-admin-password`.
AdGuard Home has no web page to change a password; set `ADMIN_PASSWORD` and
restart `adguardhome.service` to change `admin`'s password and remove that file.
AdGuard Home uses its own local accounts and has no OIDC sign-in.

## Limits

At each start the stack sets `http.address` to `0.0.0.0:3000`,
`dns.bind_hosts` to `["0.0.0.0"]`, `dns.port` to `5300` and `dhcp.enabled` to
`false`. Changes to those four options in the web interface are undone at the
next start; upstream DNS servers, filter lists, DNS rewrites, client rules and
other settings persist.

The integrated DHCP server is disabled (`allowDHCP` is `false`), so your router
stays in charge of DHCP.

Backups of `/var/lib/AdGuardHome` keep `AdGuardHome.yaml` and exclude `/data/**`
and `/first-admin-password`. On restore, AdGuard Home downloads its configured
filter lists again and starts fresh query logs and statistics.

<!-- manifest:start -->
<!-- Made from homelab-stack.json. Change the manifest, not these lines. -->

AdGuard Home network-wide ad and tracker blocking DNS server.

## Services

- [AdGuard Home](https://adguard.com/adguard-home/overview.html) (`adguardhome.service`): Network-wide ads and trackers blocking DNS server.

## Grants

You approve each of these before the stack starts.

- Route: `dns.<your domain>` to port 3000 in the stack. AdGuard Home web interface.
- Port: 53/udp on the host to port 5300 in the stack, from the LAN of the host, the addresses you give in `DNS_CLIENTS`. DNS queries over UDP.
- Port: 53/tcp on the host to port 5300 in the stack, from the LAN of the host, the addresses you give in `DNS_CLIENTS`. DNS queries over TCP.

## Variables

| Name | Kind | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `DNS_CLIENTS` | address | no |  | Who else may query DNS on port 53 (UDP and TCP), besides the LAN: the VPN, the tailnet or other addresses. |
| `ADMIN_PASSWORD` | secret | no |  | Password for the admin account. Unset at the first start, the stack makes a random one and writes it to /var/lib/AdGuardHome/first-admin-password. |

## Backup

The stack recommends these folders. None is backed up until you add it to a backup.

- AdGuard Home configuration: `/var/lib/AdGuardHome` in the stack.
  - Without `/data/**`. Downloaded filter lists, live query logs, statistics and sessions. Filter lists download again.
  - Without `/first-admin-password`. Initial generated password file.

## Health

An update is kept when all of this holds, and rolled back when it does not.

- `adguardhome.service` is active.
- Port 3000 answers at `/login.html`.

Manifest version 1.2, built with nixpkgs `nixos-unstable`. Runs on [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

<!-- manifest:end -->

## License

MIT, see [LICENSE](LICENSE).

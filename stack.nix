{
  config,
  lib,
  pkgs,
  ...
}:

# AdGuard Home from nixpkgs' module, serving DNS on port 5300 (forwarded from
# host port 53 UDP and TCP) and its web UI on port 3000.
#
# Runs as a static system user so /var/lib/AdGuardHome is a plain directory
# owned by adguardhome:adguardhome for clean backup paths and disk measurement.
# Host port 53 forwards to 5300 so stack-base's systemd-resolved stub listener
# on 127.0.0.53:53 stays untouched. DHCP is disabled.

let
  httpPort = 3000;
  dnsPort = 5300;
  stateDir = "/var/lib/AdGuardHome";
  configFile = "${stateDir}/AdGuardHome.yaml";
  stageDir = "/run/AdGuardHome/homelab";

  # Copies ADMIN_PASSWORD (if set) from root-owned /run/secrets into a
  # runtime directory readable by adguardhome. Runs as root ("+") before
  # preStart; preStart removes the directory before AdGuardHome starts.
  stageSecrets = pkgs.writeShellScript "adguardhome-stage-secrets" ''
    set -eu
    umask 077
    rm -rf ${stageDir}
    install -d -m 0700 -o adguardhome -g adguardhome ${stageDir}
    if [ -s /run/secrets/ADMIN_PASSWORD ]; then
      install -m 0400 -o adguardhome -g adguardhome /run/secrets/ADMIN_PASSWORD ${stageDir}/ADMIN_PASSWORD
    fi
  '';
in
{
  users.users.adguardhome = {
    isSystemUser = true;
    group = "adguardhome";
    home = stateDir;
  };
  users.groups.adguardhome = { };

  services.adguardhome = {
    enable = true;
    openFirewall = false;
    allowDHCP = false;
    mutableSettings = true;
    settings = {
      http = {
        address = "0.0.0.0:${toString httpPort}";
      };
      dns = {
        bind_hosts = [ "0.0.0.0" ];
        port = dnsPort;
      };
      dhcp = {
        enabled = false;
      };
    };
  };

  systemd.services.adguardhome = {
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = "adguardhome";
      Group = "adguardhome";
      StateDirectoryMode = "0700";
      ExecStartPre = lib.mkBefore [ "+${stageSecrets}" ];
    };

    # Runs as adguardhome right after nixpkgs' preStart (which creates or
    # merges AdGuardHome.yaml): applies ADMIN_PASSWORD when set, or creates an
    # initial admin account with a random password on first start when no user
    # exists yet.
    preStart = lib.mkAfter ''
      trap 'rm -rf ${stageDir}' EXIT

      hash_password() {
        printf '%s\n' "$1" | ${pkgs.apacheHttpd}/bin/htpasswd -inBC 10 "" | ${pkgs.coreutils}/bin/tr -d ':\n'
      }

      if [ -s "${stageDir}/ADMIN_PASSWORD" ]; then
        admin_pass=$(cat "${stageDir}/ADMIN_PASSWORD")
        admin_hash=$(hash_password "$admin_pass")
        ADMIN_HASH="$admin_hash" ${pkgs.yq-go}/bin/yq '
          .users = (.users // []) |
          if (.users | any_c(.name == "admin")) then
            (.users[] | select(.name == "admin")).password = strenv(ADMIN_HASH)
          else
            .users += [{"name": "admin", "password": strenv(ADMIN_HASH)}]
          end
        ' '${configFile}' > '${configFile}.tmp'
        chmod 0600 '${configFile}.tmp'
        mv '${configFile}.tmp' '${configFile}'
        rm -f '${stateDir}/first-admin-password'
      elif [ "$(${pkgs.yq-go}/bin/yq '(.users // []) | length' '${configFile}')" = "0" ]; then
        admin_pass=$(${pkgs.openssl}/bin/openssl rand -base64 18 | ${pkgs.coreutils}/bin/tr -d '\n')
        admin_hash=$(hash_password "$admin_pass")
        ADMIN_HASH="$admin_hash" ${pkgs.yq-go}/bin/yq '
          .users = [{"name": "admin", "password": strenv(ADMIN_HASH)}]
        ' '${configFile}' > '${configFile}.tmp'
        chmod 0600 '${configFile}.tmp'
        mv '${configFile}.tmp' '${configFile}'
        (
          umask 077
          printf '%s\n' "$admin_pass" > '${stateDir}/first-admin-password.tmp'
          chmod 0600 '${stateDir}/first-admin-password.tmp'
          mv '${stateDir}/first-admin-password.tmp' '${stateDir}/first-admin-password'
        )
      fi
    '';
  };
}

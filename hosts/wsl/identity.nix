{ config, pkgs, ... }:

let
  authentik = config.services.authentik;
  pilotPort = 4180;
  authentikPort = 9000;
  pilotUrl = "http://localhost:${toString pilotPort}";
  authentikUrl = "http://localhost:${toString authentikPort}";
  stateDirectory = "authentik-wsl-pilot";
  statePath = "/var/lib/${stateDirectory}";
  blueprints = pkgs.runCommand "authentik-wsl-blueprints" { } ''
    mkdir -p "$out"
    cp -r ${authentik.authentikComponents.staticWorkdirDeps}/blueprints/. "$out/"
    chmod u+w "$out"
    cp ${./identity-pilot.yaml} "$out/identity-pilot.yaml"
  '';
in
{
  services.authentik = {
    enable = true;
    environmentFile = "${statePath}/authentik.env";
    settings = {
      blueprints_dir = blueprints;
      disable_startup_analytics = true;
      listen = {
        http = "127.0.0.1:${toString authentikPort}";
        https = "";
        metrics = "127.0.0.1:9300";
      };
    };
  };

  services.oauth2-proxy = {
    enable = true;
    provider = "oidc";
    clientID = "wsl-identity-pilot";
    keyFile = "${statePath}/oauth2-proxy.env";
    oidcIssuerUrl = "${authentikUrl}/application/o/wsl-identity-pilot/";
    httpAddress = "127.0.0.1:${toString pilotPort}";
    redirectURL = "${pilotUrl}/oauth2/callback";
    upstream = [ "static://200" ];
    email.domains = [ "*" ];
    cookie = {
      name = "wsl_identity_pilot";
      secure = false;
      expire = "5m";
    };
    extraConfig = {
      allowed-group = "WSL Pilot Users";
      code-challenge-method = "S256";
      # Lab accounts are administrator-created. Access is based on the group claim.
      insecure-oidc-allow-unverified-email = true;
      skip-provider-button = true;
    };
  };

  systemd.services = {
    authentik-pilot-secrets = {
      description = "Provision local authentik pilot credentials";
      path = [ pkgs.openssl ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = stateDirectory;
        StateDirectoryMode = "0700";
        WorkingDirectory = statePath;
        UMask = "0077";
      };
      script = ''
        set -euo pipefail
        if ! test -f keys; then
          secret_key=$(openssl rand -hex 48)
          client_secret=$(openssl rand -hex 32)
          cookie_secret=$(openssl rand -base64 32 | tr '+/' '-_')
          printf 'secret_key=%s\nclient_secret=%s\ncookie_secret=%s\n' \
            "$secret_key" "$client_secret" "$cookie_secret" > keys.tmp
          mv -T keys.tmp keys
        fi

        source ./keys
        printf 'AUTHENTIK_SECRET_KEY=%s\nPILOT_OIDC_CLIENT_SECRET=%s\n' \
          "$secret_key" "$client_secret" > authentik.env.tmp
        mv -T authentik.env.tmp authentik.env
        printf 'OAUTH2_PROXY_CLIENT_SECRET=%s\nOAUTH2_PROXY_COOKIE_SECRET=%s\n' \
          "$client_secret" "$cookie_secret" > oauth2-proxy.env.tmp
        mv -T oauth2-proxy.env.tmp oauth2-proxy.env
      '';
    };

    authentik-migrate = {
      requires = [ "authentik-pilot-secrets.service" ];
      after = [ "authentik-pilot-secrets.service" ];
    };

    oauth2-proxy = {
      requires = [ "authentik-pilot-secrets.service" ];
      wants = [ "authentik.service" ];
      after = [ "authentik-pilot-secrets.service" "authentik.service" ];
      # The issuer is discoverable after the worker applies the blueprint.
      startLimitIntervalSec = 0;
      serviceConfig.RestartSec = "5s";
    };
  };
}

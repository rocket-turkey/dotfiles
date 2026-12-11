{ wazuh-docker }:
{ pkgs, ... }:

let
  python = pkgs.python3.withPackages (ps: [ ps.bcrypt ps.pyyaml ]);
  compose = pkgs.lib.getExe pkgs.docker-compose;
  upstream = "${wazuh-docker}/single-node";
in
{
  virtualisation.docker.enable = true;
  boot.kernel.sysctl."vm.max_map_count" = 262144;
  environment.systemPackages = [ pkgs.docker-compose ];

  systemd.services.wazuh-lab = {
    description = "Local Wazuh manager, indexer and dashboard";
    wantedBy = [ "multi-user.target" ];
    requires = [ "docker.service" ];
    after = [ "docker.service" "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "wazuh-lab";
      StateDirectoryMode = "0700";
      WorkingDirectory = "/var/lib/wazuh-lab";
      UMask = "0077";
      TimeoutStartSec = "20min";
    };
    script = ''
      ${python}/bin/python ${./wazuh-compose.py} ${upstream}
      if ! test -s config/wazuh_indexer_ssl_certs/wazuh.dashboard.pem; then
        ${compose} --project-name wsl-wazuh --file generate-indexer-certs.yml run --rm generator
      fi
      ${compose} --project-name wsl-wazuh --file compose.json up --detach
    '';
    postStop = ''
      if test -s compose.json; then
        ${compose} --project-name wsl-wazuh --file compose.json down
      fi
    '';
  };

  services.wazuh.agent = {
    enable = true;
    managerAddress = "127.0.0.1";
    extraConfig = ''
      <localfile>
        <log_format>journald</log_format>
        <location>journald</location>
      </localfile>
    '';
  };

  systemd.services.wazuh-agent = {
    requires = [ "wazuh-lab.service" ];
    after = [ "wazuh-lab.service" ];
  };
}

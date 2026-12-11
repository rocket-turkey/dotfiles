# NixOS-WSL workstation

From the repository root inside NixOS-WSL, switch to one of these profiles.

| Profile | Command |
| --- | --- |
| Workstation and authentik pilot | `sudo nixos-rebuild switch --flake .#wsl` |
| Workstation, authentik pilot, and Wazuh lab | `sudo nixos-rebuild switch --flake .#wsl-wazuh` |

Before the first switch on a fresh distro, restore the age identity that matches `.sops.yaml` to `/home/nixos/.config/sops/age/keys.txt` with mode `0600`.

## authentik pilot

1. After the switch, open [initial setup](http://localhost:9000/if/flow/initial-setup/) in your Windows browser and set the local administrator password.
2. In the admin interface, confirm the **WSL Identity Pilot** blueprint has applied. Create a non-admin test user with a lab email address and add them to **WSL Pilot Users**.
3. Open the [pilot app](http://localhost:4180/) in a private browser window and sign in as the test user. Enroll a TOTP authenticator when prompted. A successful sign-in returns the protected page.
4. Remove the test user from the group. A fresh sign-in should be denied. Check the existing session separately. The pilot app cookie expires after five minutes.

Both HTTP listeners bind to loopback for the local lab. The pilot uses authentik Community and exercises application access and MFA. Service credentials are generated on first start and persisted in the root-only directory `/var/lib/authentik-wsl-pilot`.

## Wazuh lab

The `wsl-wazuh` profile adds Docker for the manager, indexer, and dashboard, and runs a native Wazuh agent under systemd in NixOS-WSL. Allow at least 4 CPU cores, 8 GB of memory and 50 GB of Docker storage for the lab. The first start pulls the images and generates local TLS certificates.

Open the [Wazuh dashboard](https://localhost:8443/) after it starts. The dashboard serves a lab-generated certificate. Sign in as `admin` with the password from `sudo cat /var/lib/wazuh-lab/dashboard-password`.

Check the stack and the local journald agent with the following commands. The dashboard’s Agent management view should show `nixos-wsl` after enrollment.

```sh
sudo systemctl status wazuh-lab.service wazuh-agent.service
sudo docker-compose --project-name wsl-wazuh --file /var/lib/wazuh-lab/compose.json ps
sudo journalctl -u wazuh-agent.service -b
```

Switch back to `.#wsl` to stop the Wazuh lab. The Docker volumes, TLS material, and credentials stay on disk for the next run.

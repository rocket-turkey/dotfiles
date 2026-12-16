# Docker from PowerShell

The Windows launcher runs the Docker CLI in the WSL 2 distribution named
`NixOS`. Docker Engine, Compose and Buildx come from the `wsl` flake.
The launcher uses the current directory, so Compose can find a project on
your Windows drive. Use Linux paths for explicit bind mounts, such as
`/mnt/c/Projects/demo`.

## Set up a new machine

1. Install [NixOS-WSL](https://nix-community.github.io/NixOS-WSL/) on x64
   Windows. Confirm the distribution name with `wsl --list --verbose`.
   Keep the default Linux user `nixos` and Windows interop enabled.
2. In NixOS, clone this repository into `~/dotfiles` using an account with
   access to the repository. If Git is missing, run `nix-shell -p git` first.

   ```bash
   git clone https://github.com/rocket-turkey/dotfiles.git ~/dotfiles
   ```

   Restore the existing
   SOPS age key securely to `~/.config/sops/age/keys.txt` with mode `0600`
   before activating the full workstation configuration. Keep the key out
   of Git. The flake adds `nixos` to the Docker group, which grants
   root-equivalent access inside NixOS.

   ```bash
   cd ~/dotfiles
   sudo nixos-rebuild switch --flake .#wsl
   ```

3. Open a fresh NixOS session to pick up group membership and Home Manager
   tools. Run the following as your regular user.

   ```bash
   cd ~/dotfiles
   docker version
   just docker-launcher
   ```

   The same installer runs under `just windows`. The recipe builds from a
   temporary Windows directory and uses `RemoteSigned` for that PowerShell
   process only. It uses Windows PowerShell
   and the x64 .NET Framework C# compiler to build `docker-wsl.cs`, installs
   `%USERPROFILE%\.local\bin\docker.exe`, and adds that directory to the
   Windows user PATH if needed. If PATH changed, sign out of Windows and
   back in. Rerun `just docker-launcher` to update the launcher.

4. Verify from PowerShell. The first command should resolve to your
   `.local\bin\docker.exe`. Check for an earlier Docker installation or
   alias if a different command wins.

   ```powershell
   Get-Command docker -All
   docker version
   docker compose version
   docker run --rm hello-world
   ```

From a Windows checkout you can also run
`.\windows\install-docker-launcher.ps1` in PowerShell. The installer
refuses to overwrite an unrecognized executable. Use `-ReplaceExisting`
only after checking that the file at the destination is safe to replace.

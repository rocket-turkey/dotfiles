# Declarative Windows and NixOS-WSL workstation

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

host := "wsl"
distro := "NixOS"
repo := justfile_directory()
flake := repo + "#" + host
secrets := repo + "/secrets/secrets.yaml"
backup_dir := "/mnt/c/WSL-Backups"

# Display available commands
default:
    @just --list

# ── NixOS ───────────────────────────────────

# Rebuild NixOS and Home Manager
rebuild:
    sudo nixos-rebuild switch --flake "{{flake}}"

# Build without activating
build:
    nixos-rebuild build --flake "{{flake}}"

# Temporarily activate configuration
test:
    sudo nixos-rebuild test --flake "{{flake}}"

# Validate flake configuration
check:
    nix flake check "{{repo}}"

# Display flake information
info:
    nix flake metadata "{{repo}}"

# Update flake dependencies
update-flake:
    nix flake update --flake "{{repo}}"

# Update and rebuild NixOS
update: scan update-flake check rebuild

# Roll back to previous generation
rollback:
    sudo nixos-rebuild switch --rollback

# List system generations
generations:
    sudo nix-env --list-generations --profile /nix/var/nix/profiles/system

# Remove generations older than 30 days
clean:
    sudo nix-collect-garbage --delete-older-than 30d

# Optimize the Nix store
optimize:
    sudo nix-store --optimise

# ── Windows ─────────────────────────────────

# Install the Windows tools managed by this repo
windows: docker-launcher

# Build the PowerShell Docker launcher for NixOS
docker-launcher:
    #!/usr/bin/env bash
    set -euo pipefail
    # Windows PowerShell treats the WSL share as a remote script location.
    temp=$(powershell.exe -NoProfile -NonInteractive -Command '[IO.Path]::GetTempPath()' | tr -d '\r')
    build=$(mktemp -d "$(wslpath -u "$temp")/docker-launcher.XXXXXXXX")
    trap 'rm -f "$build/docker-wsl.cs" "$build/install-docker-launcher.ps1"; rmdir "$build"' EXIT
    cp windows/{docker-wsl.cs,install-docker-launcher.ps1} "$build/"
    powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "$(wslpath -w "$build/install-docker-launcher.ps1")"

# Upgrade Windows applications
windows-update:
    winget.exe upgrade --all

# List installed Windows applications
windows-list:
    winget.exe list

# Export Windows application inventory
windows-export:
    winget.exe export -o "$(wslpath -w '{{repo}}/windows/packages.json')"

# Import Windows application inventory
windows-import:
    winget.exe import -i "$(wslpath -w '{{repo}}/windows/packages.json')"

# Apply Windows DSC configuration
windows-configure:
    winget.exe configure -f "$(wslpath -w '{{repo}}/windows/configuration.dsc.yaml')"

# ── Security ────────────────────────────────

# Scan repository files for secrets
scan:
    gitleaks dir --redact "{{repo}}"

# Scan entire Git history for secrets
scan-history:
    gitleaks git --redact --log-opts="--all" "{{repo}}"

# Install Git pre-commit hooks
hooks:
    pre-commit install

# Run pre-commit checks
hooks-check:
    pre-commit run --all-files

# Edit encrypted secrets
secrets-edit:
    sops "{{secrets}}"

# Verify secrets can be decrypted without displaying them
secrets-check:
    sops --decrypt "{{secrets}}" > /dev/null
    @echo "Secrets decrypted successfully."

# Update encryption recipients
secrets-rekey:
    sops updatekeys "{{secrets}}"

# Display public age key
age-public:
    age-keygen -y "$HOME/.config/sops/age/keys.txt"

# ── Git ─────────────────────────────────────

# Display repository status
status:
    git status

# Display configuration changes
diff:
    git diff
    git diff --cached

# Pull latest changes
pull:
    git pull --ff-only

# Scan, stage and commit changes
commit message: scan
    git add .
    gitleaks git --pre-commit --staged --redact
    git commit -m "{{message}}"

# Scan Git history before pushing
push: scan scan-history
    git push

# ── Backup ──────────────────────────────────

# Export WSL distribution
backup:
    mkdir -p "{{backup_dir}}"
    wsl.exe --export "{{distro}}" "$(wslpath -w '{{backup_dir}}')\\nixos-$(date +%Y-%m-%d-%H%M%S).tar"

# ── Workstation ─────────────────────────────

# Validate workstation configuration
verify: scan check secrets-check

# Install workstation configuration
bootstrap: scan rebuild hooks windows

# Update Linux and Windows
update-all: update windows-update

# Perform Linux maintenance
maintenance: clean optimize

# Display workstation information
doctor:
    @echo "=== NixOS ==="
    nixos-version
    @echo "=== Nix ==="
    nix --version
    @echo "=== Home Manager ==="
    @systemctl show "home-manager-$(whoami).service" --property=LoadState,ActiveState,Result
    @echo "=== Just ==="
    just --version
    @echo "=== Gitleaks ==="
    gitleaks version
    @echo "=== SOPS ==="
    sops --version
    @echo "=== Age ==="
    age --version
    @echo "=== WinGet ==="
    winget.exe --version
    @echo "=== WSL ==="
    wsl.exe --list --verbose

import json
import secrets
import shutil
import sys
from pathlib import Path

import bcrypt
import yaml


def write_file(path, contents, mode):
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(contents)
    temporary.chmod(mode)
    temporary.replace(path)


def read_yaml(path):
    return yaml.safe_load(path.read_text())


def set_environment(service, **values):
    environment = dict(entry.split("=", 1) for entry in service["environment"])
    environment.update(values)
    service["environment"] = environment


def main():
    upstream = Path(sys.argv[1])
    state = Path.cwd()
    config = state / "config"
    upstream_config = upstream / "config"
    for source in upstream_config.rglob("*"):
        if source.is_file():
            destination = config / source.relative_to(upstream_config)
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, destination)
            destination.chmod(0o644)
    (config / "wazuh_indexer_ssl_certs").mkdir(exist_ok=True)
    shutil.copyfile(upstream / "generate-indexer-certs.yml", state / "generate-indexer-certs.yml")
    certificates_file = config / "certs.yml"
    certificates = read_yaml(certificates_file)
    certificates["nodes"]["dashboard"][0]["ip"] = "localhost"
    write_file(certificates_file, yaml.safe_dump(certificates), 0o644)

    password_file = state / "credentials.json"
    if not password_file.exists():
        passwords = {name: f"Aa1!{secrets.token_hex(24)}" for name in ("admin", "dashboard", "api")}
        for name in ("admin", "dashboard"):
            passwords[f"{name}_hash"] = bcrypt.hashpw(passwords[name].encode(), bcrypt.gensalt()).decode()
        write_file(password_file, json.dumps(passwords), 0o600)
    passwords = json.loads(password_file.read_text())
    write_file(state / "dashboard-password", passwords["admin"] + "\n", 0o600)

    user_file = config / "wazuh_indexer/internal_users.yml"
    upstream_users = read_yaml(user_file)
    users = {"_meta": upstream_users["_meta"]}
    for user, key in [("admin", "admin"), ("kibanaserver", "dashboard")]:
        users[user] = upstream_users[user]
        users[user]["hash"] = passwords[f"{key}_hash"]
    write_file(user_file, yaml.safe_dump(users), 0o644)

    dashboard_file = config / "wazuh_dashboard/wazuh.yml"
    dashboard_settings = read_yaml(dashboard_file)
    for host in dashboard_settings["hosts"]:
        for settings in host.values():
            settings["password"] = passwords["api"]
    write_file(dashboard_file, yaml.safe_dump(dashboard_settings), 0o644)

    compose = read_yaml(upstream / "docker-compose.yml")
    manager = compose["services"]["wazuh.manager"]
    indexer = compose["services"]["wazuh.indexer"]
    dashboard = compose["services"]["wazuh.dashboard"]
    manager["ports"] = ["127.0.0.1:1514:1514", "127.0.0.1:1515:1515"]
    del indexer["ports"]
    dashboard["ports"] = ["127.0.0.1:8443:5601"]
    set_environment(
        manager,
        INDEXER_URL="https://wazuh.indexer:9200",
        INDEXER_PASSWORD=passwords["admin"],
        API_PASSWORD=passwords["api"],
    )
    set_environment(
        dashboard,
        INDEXER_PASSWORD=passwords["admin"],
        DASHBOARD_PASSWORD=passwords["dashboard"],
        API_PASSWORD=passwords["api"],
    )
    write_file(state / "compose.json", json.dumps(compose, indent=2) + "\n", 0o600)


if __name__ == "__main__":
    main()

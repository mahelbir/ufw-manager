# ufw-manager

[![docker image ver.](https://img.shields.io/github/v/release/mahelbir/ufw-manager?label=docker%20image%20ver.)](https://github.com/mahelbir/ufw-manager/pkgs/container/ufw-manager)
[![GitHub License](https://img.shields.io/github/license/mahelbir/ufw-manager)](https://github.com/mahelbir/ufw-manager/blob/HEAD/LICENSE)

An ergonomic UFW wrapper for servers running Docker behind
[ufw-docker](https://github.com/chaifeng/ufw-docker)

## Why

`ufw deny` doesn't block published Docker container ports. That traffic goes
through `FORWARD`, so ufw's `INPUT` rules never see it. [`ufw-docker`](https://github.com/chaifeng/ufw-docker)
fixes this by sending Docker's `DOCKER-USER` chain through ufw, so
`ufw route ...` rules filter container traffic. `ufw-manager` makes those
route rules easier to manage, with route mode on by default.

- **Route mode on by default**: rules go to `FORWARD`, so they actually
  apply to container ports.
- **Interactive wizards** with a preview before execution.
- **Safe multi-rule delete**: deletes from the highest number down, so
  indexes don't shift.
- **REPL shell**: no more retyping `docker compose run --rm ufw-manager …`.
- **Zero host install** in Docker mode: the container runs the host's ufw
  through `nsenter`. Or drop the script on any Linux host and run it
  standalone.
- **[Template shortcuts](TEMPLATES.md)**: `.tpl` files turn `ufw pg`,
  `ufw ssh`, etc. into pre-filled wizards.

## Requirements

- **ufw** (required): installed and enabled on the host.
- **[ufw-docker](https://github.com/chaifeng/ufw-docker)** (required for route mode, the default): install it on the
  host. Without it, route rules are added but don't filter published container ports. Skip it only if you run with
  route mode off.

## How to Install

### Docker (Recommended)

Grab the compose file and start the container in the background:

```bash
curl -O https://raw.githubusercontent.com/mahelbir/ufw-manager/main/docker-compose.yaml
docker compose up -d
```

The compose file runs with `pid: host`, `network_mode: host`, and
`privileged: true`. All three are required. The container enters PID 1's
mount, uts, ipc, net, and pid namespaces via `nsenter`, so ufw runs on the
host with the host's own binary and `/etc/ufw` config. No firewall state is
bind-mounted; iptables state stays on the host.

### Standalone

The script needs bash on the host; your login shell (zsh, fish, …) doesn't
matter. Clone the repo and drop the script into `/usr/local/bin`:

```bash
git clone https://github.com/mahelbir/ufw-manager.git
cd ufw-manager
sudo install -m 755 src/ufw-manager /usr/local/bin/ufw-manager
```

When run directly on the host, the script sees that its mount namespace
matches PID 1's and calls `ufw` directly, with no `nsenter` and no Docker.

## Usage

### Docker

Open a REPL on the running container:

```bash
docker exec -it ufw-manager ufw shell
```

Or run one-shot commands:

```bash
docker exec -it ufw-manager ufw allow
docker exec -it ufw-manager ufw list
```

If you'd rather not keep a container running, use the disposable form:

```bash
docker compose run --rm ufw-manager shell
docker compose run --rm ufw-manager list
```

### Standalone

```bash
sudo ufw-manager shell
sudo ufw-manager allow
sudo ufw-manager list
```

## Templates

Templates turn repetitive rules into single-word commands. Drop a `.tpl`
file into the templates folder and `ufw <name>` opens the wizard with port
and protocol pre-filled. Usually only the IP is left, which you type or
pass as an arg:

```bash
ufw pg                 # allow:5432:$1:tcp → prompts for IP
ufw pg 1.2.3.4         # same, IP from argv
```

Templates must be owned by root and writable by no one else, because their
`$N=` lines run as root. The script refuses any other template.

See [TEMPLATES.md](TEMPLATES.md) for the full file format, placeholder
resolution order, and more examples.

## Route Mode

`ufw route ...` writes rules to the `FORWARD` chain, which Docker's
published-port traffic passes through. Plain `ufw ...` writes to `INPUT`,
which only covers traffic that ends on the host itself. On a server that
mostly handles container traffic, you want route mode nearly all of the
time, so it's the default here.

When route mode is **on**, every rule verb is transparently prefixed:

```
allow from 1.2.3.4 to any port 5432 proto tcp
  → ufw route allow from 1.2.3.4 to any port 5432 proto tcp
```

When route mode is **off**, the rule is sent to ufw unchanged, and you can
use native shorthand like `allow 22/tcp` to protect the host's own services.

**Toggle at runtime:**

```bash
ufw route-mode            # show current mode
ufw route-mode on         # force on
ufw route-mode off        # force off
ufw route-mode toggle     # flip
```

Inside the REPL, the prompt shows the active mode in brackets:

```
ufw[on]> allow from 1.2.3.4 to any port 5432 proto tcp
ufw[on]> route-mode off
route-mode: off
ufw[off]> allow 22/tcp
```

**Set the initial mode via `UFW_ROUTE_MODE` env var:**

```bash
# Docker (one-shot)
docker compose run --rm -e UFW_ROUTE_MODE=off ufw-manager allow 22/tcp

# Docker (exec into running container)
docker exec -it -e UFW_ROUTE_MODE=off ufw-manager ufw allow 22/tcp

# Standalone
sudo UFW_ROUTE_MODE=off ufw-manager allow 22/tcp
```

Or set it permanently in `docker-compose.yaml`:

```yaml
services:
  ufw-manager:
    image: ghcr.io/mahelbir/ufw-manager
    environment:
      UFW_ROUTE_MODE: "on"   # or "off"
    # ...
```

Accepted values: `on` (default) or `off`.

## Commands

| Command                        | Description                                         |
|--------------------------------|-----------------------------------------------------|
| `allow` / `deny`               | Interactive wizard (port → IP → protocol → preview) |
| `allow [args]` / `deny [args]` | Pass args to ufw (route-prefixed when mode is on)   |
| `delete` / `del`               | Interactive wizard: numbers or `:port[/proto]`      |
| `delete [args]` / `del [args]` | Pass args to ufw                                    |
| `list` /  `ls`                 | Alias for `ufw status numbered`                     |
| `route-mode [on/off/toggle]`   | Show or change route mode                           |
| `shell`                        | Interactive REPL                                    |
| `<name> [args]`                | Run `<name>.tpl` (see [TEMPLATES.md](TEMPLATES.md)) |
| `help`                         | Built-in help                                       |

Any other command goes to host ufw as-is, with the route prefix added to
rule verbs when route mode is on.

## How to Update

### Docker

Before updating, check the latest [docker-compose.yaml](docker-compose.yaml) for changes.

```bash
docker compose pull
docker compose up -d --force-recreate
```

### Standalone

Pull the latest changes and reinstall:

```bash
git pull
sudo install -m 755 src/ufw-manager /usr/local/bin/ufw-manager
```

## Support

If this project helps you, please consider giving it a [Star ⭐️](https://github.com/mahelbir/ufw-manager) on GitHub.
This will encourage us to continue developing and maintaining this project.
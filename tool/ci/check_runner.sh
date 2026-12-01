#!/bin/sh
# Checks that a self-hosted runner has what a job needs, and says what is
# missing. Usage: check_runner.sh [sudo] [docker] [command ...]
missing=""
for need in "$@"; do
  case "$need" in
    sudo) sudo -n true 2>/dev/null || missing="$missing
- passwordless sudo for the runner user (add: <user> ALL=(ALL) NOPASSWD:ALL)" ;;
    docker) docker info >/dev/null 2>&1 || missing="$missing
- Docker, usable by the runner user (install docker, then: sudo usermod -aG docker <user>, and restart the runner)" ;;
    *) command -v "$need" >/dev/null 2>&1 || missing="$missing
- the command '$need'" ;;
  esac
done
if [ -n "$missing" ]; then
  echo "::error::The self-hosted runner is missing:$missing"
  printf 'The self-hosted runner is missing:%s\n' "$missing"
  exit 1
fi
echo "Self-hosted runner has: $*"

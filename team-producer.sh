#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
broker="${1:-}"
if [[ -z "$broker" && -f .config/team-broker ]]; then broker="$(cat .config/team-broker)"; fi
if [[ ! "$broker" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]]; then
 echo 'Usage: bash team-producer.sh WINDOWS_BROKER_IP'; exit 1
fi
mkdir -p .config
printf '%s\n' "$broker" > .config/team-broker
exec bash kafka/chat.sh producer Gleb "$broker:9092,$broker:9094,$broker:9096" lab4-group

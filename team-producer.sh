#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
server="$(cat .config/team-server)"
exec bash kafka/chat.sh producer Gleb "$server:9092,$server:9094,$server:9096" lab4-group

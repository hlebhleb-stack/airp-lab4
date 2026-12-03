#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
server="${1:-$(ipconfig getifaddr en0 2>/dev/null || true)}"
if [[ ! "$server" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]]; then
 echo 'Usage: bash team-host.sh YOUR_WIFI_IP'; exit 1
fi
mkdir -p .config
printf '%s\n' "$server" > .config/team-server
if ! curl -fsS --max-time 3 http://localhost:8079/TimeService/api/time >/dev/null; then
 nohup bash server/compile_run.sh > .config/team-tomcat.log 2>&1 &
 echo "$!" > .config/team-tomcat.pid
 ready=false
 for attempt in {1..60}; do
  if curl -fsS --max-time 1 http://localhost:8079/TimeService/api/time >/dev/null 2>&1; then ready=true; break; fi
  sleep 1
 done
 if [[ "$ready" != true ]]; then echo 'See .config/team-tomcat.log';exit 1;fi
fi
bash kafka/cluster.sh stop
KAFKA_HOST="$server" bash kafka/cluster.sh start
printf '\nWebSocket chat: http://%s:8079/TimeService/chat.html\n' "$server"
printf 'Three bootstrap servers: %s:9092,%s:9094,%s:9096\n' "$server" "$server" "$server"
printf '\nProducer command from the lab4 directory:\nbash kafka/chat.sh producer Gleb %s:9092,%s:9094,%s:9096 lab4-group\n' "$server" "$server" "$server"

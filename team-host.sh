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
printf '\nWeb service: http://%s:8079/TimeService/\n' "$server"
printf 'WebSocket chat: http://%s:8079/TimeService/chat.html\n' "$server"
printf '\nNext: your Windows friend starts three brokers on THEIR computer.\nThen run: bash team-producer.sh THEIR_WINDOWS_IP\n'

#!/usr/bin/env bash
set -euo pipefail
# Сначала запустите compile_run.sh. Публичный адрес печатается в консоли.
exec "$HOME/Applications/cloudflared" tunnel --url http://localhost:8079 --no-autoupdate

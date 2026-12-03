#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export JAVA_HOME="$(/usr/libexec/java_home -v 21)"
export KAFKA_HEAP_OPTS="-Xms128m -Xmx256m"
KAFKA_HOME="${KAFKA_HOME:-$HOME/Applications/kafka_2.12-3.7.2}"
runtime="$HOME/.local/share/airp-lab4-kafka"
host="${KAFKA_HOST:-localhost}"
servers="$host:9092,$host:9094,$host:9096"
mkdir -p "$runtime"
case "${1:-}" in
start)
 if [[ ! -f "$runtime/cluster-id" ]]; then "$KAFKA_HOME/bin/kafka-storage.sh" random-uuid > "$runtime/cluster-id"; fi
 for id in 1 2 3; do
  port=$((9090 + id * 2))
  controller=$((port + 1))
  if [[ -f "$runtime/$id.pid" ]] && kill -0 "$(cat "$runtime/$id.pid")" 2>/dev/null; then continue; fi
  cat > "$runtime/$id.properties" <<EOF
process.roles=broker,controller
node.id=$id
controller.quorum.voters=1@localhost:9093,2@localhost:9095,3@localhost:9097
listeners=PLAINTEXT://0.0.0.0:$port,CONTROLLER://localhost:$controller
advertised.listeners=PLAINTEXT://$host:$port
controller.listener.names=CONTROLLER
listener.security.protocol.map=CONTROLLER:PLAINTEXT,PLAINTEXT:PLAINTEXT
inter.broker.listener.name=PLAINTEXT
log.dirs=$runtime/data-$id
num.partitions=6
default.replication.factor=3
min.insync.replicas=2
offsets.topic.replication.factor=3
transaction.state.log.replication.factor=3
transaction.state.log.min.isr=2
group.initial.rebalance.delay.ms=1000
EOF
  if [[ ! -f "$runtime/data-$id/meta.properties" ]]; then
   "$KAFKA_HOME/bin/kafka-storage.sh" format -t "$(cat "$runtime/cluster-id")" -c "$runtime/$id.properties"
  fi
  nohup "$KAFKA_HOME/bin/kafka-server-start.sh" "$runtime/$id.properties" > "$runtime/$id.log" 2>&1 &
  echo "$!" > "$runtime/$id.pid"
 done
 ready=false
 for attempt in {1..30}; do
  # Создание с replication-factor=3 возможно после регистрации всех трёх брокеров.
  if "$KAFKA_HOME/bin/kafka-topics.sh" --bootstrap-server "$servers" --create --if-not-exists --topic lab4-chat --partitions 6 --replication-factor 3 > "$runtime/topic-start.log" 2>&1; then
   "$KAFKA_HOME/bin/kafka-topics.sh" --bootstrap-server "$servers" --describe --topic lab4-chat > "$runtime/topic-health.log"
   if awk '/Partition:/{split($0, parts, "Isr: "); split(parts[2], fields, " "); if (split(fields[1], replicas, ",") == 3) healthy++} END {exit healthy == 6 ? 0 : 1}' "$runtime/topic-health.log"; then
    ready=true
    break
   fi
  fi
  sleep 1
 done
 if [[ "$ready" != true ]]; then echo "Проверьте $runtime/*.log"; exit 1; fi
 "$KAFKA_HOME/bin/kafka-topics.sh" --bootstrap-server "$servers" --describe --topic lab4-chat
 ;;
stop)
 for id in 1 2 3; do
  if [[ -f "$runtime/$id.pid" ]]; then kill "$(cat "$runtime/$id.pid")" 2>/dev/null || true; fi
 done
 for attempt in {1..30}; do
  running=false
  for id in 1 2 3; do
   if [[ -f "$runtime/$id.pid" ]] && kill -0 "$(cat "$runtime/$id.pid")" 2>/dev/null; then running=true; fi
  done
  if [[ "$running" == false ]]; then break; fi
  sleep 1
 done
 if [[ "$running" == true ]]; then echo "Брокеры ещё завершаются. Проверьте $runtime/*.log"; exit 1; fi
 ;;
status)
 "$KAFKA_HOME/bin/kafka-topics.sh" --bootstrap-server "$servers" --describe --topic lab4-chat
 "$KAFKA_HOME/bin/kafka-consumer-groups.sh" --bootstrap-server "$servers" --describe --group "${2:-lab4-group}" --members --verbose
 ;;
*) echo 'bash cluster.sh start|stop|status'; exit 1 ;;
esac

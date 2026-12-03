#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# != 5 ]]; then echo 'node.sh ID HOST1 HOST2 HOST3 CLUSTER_UUID'; exit 1; fi
id="$1"
case "$id" in 1) host="$2" ;; 2) host="$3" ;; 3) host="$4" ;; *) exit 1 ;; esac
export JAVA_HOME="$(/usr/libexec/java_home -v 21)"
export KAFKA_HEAP_OPTS="-Xms128m -Xmx256m"
KAFKA_HOME="${KAFKA_HOME:-$HOME/Applications/kafka_2.12-3.7.2}"
runtime="$HOME/.local/share/airp-lab4-distributed"
mkdir -p "$runtime"
cat > "$runtime/node.properties" <<EOF
process.roles=broker,controller
node.id=$id
controller.quorum.voters=1@$2:9093,2@$3:9093,3@$4:9093
listeners=PLAINTEXT://0.0.0.0:9092,CONTROLLER://0.0.0.0:9093
advertised.listeners=PLAINTEXT://$host:9092
controller.listener.names=CONTROLLER
listener.security.protocol.map=CONTROLLER:PLAINTEXT,PLAINTEXT:PLAINTEXT
inter.broker.listener.name=PLAINTEXT
log.dirs=$runtime/data
num.partitions=6
default.replication.factor=3
min.insync.replicas=2
offsets.topic.replication.factor=3
transaction.state.log.replication.factor=3
transaction.state.log.min.isr=2
EOF
if [[ ! -f "$runtime/data/meta.properties" ]]; then
 "$KAFKA_HOME/bin/kafka-storage.sh" format -t "$5" -c "$runtime/node.properties"
fi
exec "$KAFKA_HOME/bin/kafka-server-start.sh" "$runtime/node.properties"

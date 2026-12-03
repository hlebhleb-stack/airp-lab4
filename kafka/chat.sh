#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export JAVA_HOME="$(/usr/libexec/java_home -v 21)"
KAFKA_HOME="${KAFKA_HOME:-$HOME/Applications/kafka_2.12-3.7.2}"
mkdir -p out
"$JAVA_HOME/bin/javac" --release 17 -cp "$KAFKA_HOME/libs/*" -d out KafkaChat.java
exec "$JAVA_HOME/bin/java" -cp "out:$KAFKA_HOME/libs/*" KafkaChat "$@"

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export JAVA_HOME="$(/usr/libexec/java_home -v 21)"
export CATALINA_HOME="$HOME/Applications/apache-tomcat-9.0.124"
export CATALINA_BASE="$PWD/.tomcat"
maven="$HOME/Applications/Apache NetBeans 32.app/Contents/Resources/netbeans/java/maven/bin/mvn"
if [[ "${1:-}" != --run-built ]]; then "$maven" package; fi
if [[ ! -f "$CATALINA_BASE/conf/server.xml" ]]; then
 mkdir -p "$CATALINA_BASE"/{conf,logs,temp,webapps,work}
 cp -R "$CATALINA_HOME/conf/"* "$CATALINA_BASE/conf/"
fi
 sed -i '' 's/port="8080"/port="8079"/g; s/address="127.0.0.1"/address="0.0.0.0"/g; s/port="8005"/port="-1"/g' "$CATALINA_BASE/conf/server.xml"
cp target/TimeService.war "$CATALINA_BASE/webapps/"
exec "$CATALINA_HOME/bin/catalina.sh" run

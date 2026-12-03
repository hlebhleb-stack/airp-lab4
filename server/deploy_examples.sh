#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tomcat="$HOME/Applications/apache-tomcat-9.0.124"
base="$PWD/.tomcat"
if [[ ! -d "$base/webapps/examples" ]]; then
 cp -R "$tomcat/webapps/examples" "$base/webapps/examples"
fi
cp -R target/classes/com "$base/webapps/examples/WEB-INF/classes/"
cp -R target/classes/websocket "$base/webapps/examples/WEB-INF/classes/"
cp target/TimeService/WEB-INF/lib/*.jar "$base/webapps/examples/WEB-INF/lib/"
python3 - <<'PY'
from pathlib import Path
html=Path('web/chat.html').read_text().replace("new URL('websocket/chat', location.href)","new URL('/examples/websocket/chat', location.href)")
import re
html=html.replace('<!doctype html>', '<!DOCTYPE html>')
html=html.replace('<html lang="ru">', '<html xmlns="http://www.w3.org/1999/xhtml" lang="ru">')
html=html.replace(' required ', ' required="required" ').replace(' disabled>', ' disabled="disabled">')
html=re.sub(r'<(meta|input)([^>]*?)(?<!/)>', r'<\1\2 />', html)
html=html.replace('<script>', '<script><![CDATA[').replace('</script>', ']]></script>')
Path('.tomcat/webapps/examples/websocket/chat.xhtml').write_text(html)
PY
printf 'После перезапуска Tomcat: http://localhost:8079/examples/websocket/chat.xhtml\n'

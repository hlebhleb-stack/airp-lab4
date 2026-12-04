$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$launcher=Join-Path $root 'windows/lab.ps1'
$logs=Join-Path $root '.windows/test';New-Item -ItemType Directory -Force $logs | Out-Null
$jobs=@()
function Launch($role,$name) {
 $arguments="-NoProfile -ExecutionPolicy Bypass -File `"$launcher`" -Action $role -Server localhost"
 if ($name) {$arguments += " -Name $name -Group windows-ci"}
 $process=Start-Process powershell.exe -ArgumentList $arguments -PassThru -RedirectStandardOutput (Join-Path $logs "$role-$name.log") -RedirectStandardError (Join-Path $logs "$role-$name.err")
 return $process
}
function Wait-For($test,$description,$seconds=120) {
 $end=(Get-Date).AddSeconds($seconds)
 while((Get-Date) -lt $end) {if (& $test) {Write-Host "PASS $description";return};Start-Sleep -Seconds 1}
 throw "Timeout $description"
}
try {
 $server=Launch 'Server' ''; $jobs += $server
 Wait-For { try {(Invoke-WebRequest -UseBasicParsing 'http://localhost:8079/TimeService/api/time').StatusCode -eq 200} catch {$false} } 'HTTP server' 240
 $sum=(Invoke-WebRequest -UseBasicParsing 'http://localhost:8079/TimeService/api/calculate?expression=2%2B4*7').Content
 if ($sum.Trim() -ne '30') {throw "Wrong result $sum"}
 $hello=(Invoke-WebRequest -UseBasicParsing 'http://localhost:8079/TimeService/api/translate?word=hello').Content
 if (-not $hello) {throw 'No translation'}
 if ((Invoke-WebRequest -UseBasicParsing 'http://localhost:8079/TimeService/api/html').Content -notmatch '<html') {throw 'No HTML'}
 $ws=New-Object Net.WebSockets.ClientWebSocket
 $ws.ConnectAsync([Uri]'ws://localhost:8079/TimeService/websocket/chat',[Threading.CancellationToken]::None).GetAwaiter().GetResult()
 $bytes=[Text.Encoding]::UTF8.GetBytes('calc 2+4*7')
 $ws.SendAsync([ArraySegment[byte]]::new($bytes),[Net.WebSockets.WebSocketMessageType]::Text,$true,[Threading.CancellationToken]::None).GetAwaiter().GetResult()
 $found=$false
 for($i=0;$i -lt 5;$i++) {
  $buffer=New-Object byte[] 8192
  $cancel=New-Object Threading.CancellationTokenSource(10000)
  $received=$ws.ReceiveAsync([ArraySegment[byte]]::new($buffer),$cancel.Token).GetAwaiter().GetResult()
  if ([Text.Encoding]::UTF8.GetString($buffer,0,$received.Count) -match '30') {$found=$true;break}
 }
 $ws.Dispose();if (-not $found) {throw 'WebSocket result missing'}
 Write-Host 'PASS HTTP variants and real WebSocket'
 $jdk=Get-ChildItem (Join-Path $root '.tools/java') -Directory | Select-Object -First 1
 $java=Join-Path $jdk.FullName 'bin/java.exe'
 $env:JAVA_HOME=$jdk.FullName
 & (Join-Path $root '.tools/apache-maven-3.9.9/bin/mvn.cmd') -f (Join-Path $root 'client/pom.xml') package -q
 if($LASTEXITCODE){throw 'Desktop client build failed'}
 $desktopResult=& $java -cp (Join-Path $root 'client/target/classes') lab4.client.ServiceClient '/api/time'
 if($LASTEXITCODE -or ($desktopResult -notmatch 'time')){throw 'Desktop client HTTP request failed'}
 Write-Host 'PASS desktop client build and request to real server'

 & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Action BrokersStart -Server localhost
 if ($LASTEXITCODE) {throw 'Broker startup failed'}
 & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Action Check -Server 127.0.0.1 -WebServer localhost
 if ($LASTEXITCODE) {throw 'Separate web and broker address check failed'}
 for($i=1;$i -le 2;$i++) {$jobs += (Launch 'Consumer' "CI$i")}
 Wait-For {
  $good=0
  for($i=1;$i -le 2;$i++) {
   $file=Join-Path $logs "Consumer-CI$i.log"
   if(Test-Path $file) {
    $last=@(Get-Content $file -Encoding UTF8 | Where-Object {$_ -match 'lab4-chat-.*\]$'}) | Select-Object -Last 1
    if($last -and ([regex]::Matches($last,'lab4-chat-')).Count -eq 3) {$good++}
   }
  }
  $good -eq 2
 } 'two consumers assigned three partitions' 120
 $jdk=Get-ChildItem (Join-Path $root '.tools/java') -Directory | Select-Object -First 1
 $java=Join-Path $jdk.FullName 'bin/java.exe';$javac=Join-Path $jdk.FullName 'bin/javac.exe'
 $classes=Join-Path $root '.windows/producer-test';New-Item -ItemType Directory -Force $classes | Out-Null
 $libs=Join-Path $root '.tools/client-libs/*'
 & $javac --release 17 -encoding UTF-8 -cp $libs -d $classes (Join-Path $root 'kafka/KafkaChat.java')
 if($LASTEXITCODE){throw 'Producer compile failed'}
 @('before-0','before-1','before-2','before-3','before-4','before-5','/quit') | & $java '-Dfile.encoding=UTF-8' '-Dsun.stdout.encoding=UTF-8' '-Dsun.stderr.encoding=UTF-8' '-Dorg.slf4j.simpleLogger.defaultLogLevel=warn' -cp "$classes;$libs" KafkaChat producer CIProducer 'localhost:9092,localhost:9094,localhost:9096'
 if($LASTEXITCODE){throw 'Producer failed'}
 Wait-For {
  $good=0;for($i=1;$i -le 2;$i++){if((Get-Content (Join-Path $logs "Consumer-CI$i.log") -Raw) -match 'before-'){$good++}};$good -eq 2
 } 'both consumers received messages' 30
 $victim=Get-CimInstance Win32_Process | Where-Object {$_.Name -eq 'java.exe' -and $_.CommandLine -match 'KafkaChat\s+consumer\s+CI2\s'}
 if(-not $victim){throw 'Victim consumer missing'}
 $victim | ForEach-Object {Stop-Process -Id $_.ProcessId -Force}
 Wait-For {
  $good=0;for($i=1;$i -le 1;$i++) {
   $last=@(Get-Content (Join-Path $logs "Consumer-CI$i.log") -Encoding UTF8 | Where-Object {$_ -match 'lab4-chat-.*\]$'}) | Select-Object -Last 1
   if($last -and ([regex]::Matches($last,'lab4-chat-')).Count -eq 6){$good++}
  };$good -eq 1
 } 'automatic rebalance after forced consumer crash' 60
 @('after-0','after-1','after-2','after-3','after-4','after-5','/quit') | & $java '-Dfile.encoding=UTF-8' '-Dsun.stdout.encoding=UTF-8' '-Dsun.stderr.encoding=UTF-8' '-Dorg.slf4j.simpleLogger.defaultLogLevel=warn' -cp "$classes;$libs" KafkaChat producer CIProducer 'localhost:9092,localhost:9094,localhost:9096'
 Wait-For {
  $good=0;for($i=1;$i -le 1;$i++){if((Get-Content (Join-Path $logs "Consumer-CI$i.log") -Raw) -match 'after-'){$good++}};$good -eq 1
 } 'delivery continued after crash' 30
 Write-Host 'PASS complete native Windows flow'
} finally {
 foreach($job in $jobs) {
  if (Get-Process -Id $job.Id -ErrorAction SilentlyContinue) {
   Start-Process taskkill.exe -ArgumentList @('/PID',[string]$job.Id,'/T','/F') -Wait -NoNewWindow -RedirectStandardError (Join-Path $logs "cleanup-$($job.Id).log") | Out-Null
  }
 }
 & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Action BrokersStop
}

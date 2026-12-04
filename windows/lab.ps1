param(
 [ValidateSet('Setup','Server','Client','Chat','Consumer','Producer','BrokersStart','BrokersStop','Status','Check','Crash')]
 [string]$Action = 'Setup',
 [string]$Server = '',
 [string]$Name = '',
 [string]$WebServer = '',
 [string]$Group = 'lab4-group'
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Root = Split-Path $PSScriptRoot -Parent
$Tools = Join-Path $Root '.tools'
$State = Join-Path $Root '.windows'
$IsWin = $env:OS -eq 'Windows_NT'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $Utf8
$OutputEncoding = $Utf8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
New-Item -ItemType Directory -Force $Tools,$State | Out-Null
$Manifest = Get-Content (Join-Path $PSScriptRoot 'downloads.json') -Raw | ConvertFrom-Json
function Write-Utf8($Path, $Text) { [IO.File]::WriteAllText($Path, $Text, $Utf8) }
function Get-Download($Entry, $Folder) {
 New-Item -ItemType Directory -Force $Folder | Out-Null
 $file = Join-Path $Folder $Entry.name
 $algorithm = 'SHA256'; $expected = $Entry.sha256
 if (-not $expected) { $algorithm = 'SHA512'; $expected = $Entry.sha512 }
 if ((Test-Path $file) -and (Get-FileHash $file -Algorithm $algorithm).Hash -ieq $expected) { return $file }
 Write-Host ('Downloading ' + $Entry.name)
 $client = New-Object Net.WebClient
 $client.Headers.Add('User-Agent', 'airp-lab4-setup')
 try { $client.DownloadFile($Entry.url, ($file + '.partial')) } finally { $client.Dispose() }
 if ((Get-FileHash ($file + '.partial') -Algorithm $algorithm).Hash -ine $expected) { throw ('Checksum mismatch: ' + $Entry.name) }
 Move-Item -Force ($file + '.partial') $file
 return $file
}
function Use-Java {
 $local = Get-ChildItem (Join-Path $Tools 'java') -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
 if ($local) { $env:JAVA_HOME = $local.FullName }
 $suffix = ''; if ($IsWin) { $suffix = '.exe' }
 if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin/javac$suffix"))) {
  $script:Java = Join-Path $env:JAVA_HOME "bin/java$suffix"
  $script:Javac = Join-Path $env:JAVA_HOME "bin/javac$suffix"
 } else {
  $script:Java = (Get-Command java -ErrorAction Stop).Source
  $script:Javac = (Get-Command javac -ErrorAction Stop).Source
  $env:JAVA_HOME = Split-Path (Split-Path $script:Javac -Parent) -Parent
 }
 $version = (& $script:Javac -version 2>&1 | Out-String)
 if ($version -notmatch 'javac (17|18|19|20|21)\.') { throw 'Use JDK 17 or 21. Run Setup to install JDK 17.' }
}
function Setup {
 if ($IsWin -and -not (Test-Path (Join-Path $Tools 'java'))) {
  $entry = $Manifest | Where-Object name -like 'OpenJDK17U-jdk_x64_windows_hotspot_*.zip'
  $zip = Get-Download $entry (Join-Path $Tools 'downloads')
  Expand-Archive -Path $zip -DestinationPath (Join-Path $Tools 'java') -Force
 }
 Use-Java
 foreach ($name in @('apache-maven-3.9.9-bin.zip','apache-tomcat-9.0.124.zip')) {
  $entry = $Manifest | Where-Object name -eq $name
  $folder = 'apache-maven-3.9.9'; if ($name -like '*tomcat*') { $folder = 'apache-tomcat-9.0.124' }
  if (-not (Test-Path (Join-Path $Tools $folder))) {
   $zip = Get-Download $entry (Join-Path $Tools 'downloads')
   Expand-Archive -Path $zip -DestinationPath $Tools -Force
  }
 }
 foreach ($entry in ($Manifest | Where-Object name -like '*.jar')) { Get-Download $entry (Join-Path $Tools 'client-libs') | Out-Null }
 Write-Host 'Setup complete. Server and Client can also be opened as Maven projects in NetBeans.'
}
function Native($Exe, $Arguments) {
 & $Exe @Arguments
 if ($LASTEXITCODE -ne 0) { throw "Command failed ($LASTEXITCODE): $Exe" }
}
function Get-Server {
 if (-not $script:Server) {
  $config = Join-Path $State 'connection.json'
  if (Test-Path $config) { $script:Server = (Get-Content $config -Raw | ConvertFrom-Json).server }
 }
 if (-not $script:Server) { $script:Server = Read-Host 'Server IP or DNS (Gleb gives you this address)' }
 if ($script:Server -notmatch '^[a-zA-Z0-9][a-zA-Z0-9.-]*$') { throw 'Enter only an IPv4 address or DNS name, without http:// or a port.' }
 Write-Utf8 (Join-Path $State 'connection.json') (@{server=$script:Server} | ConvertTo-Json)
}
function Build($Project) {
 $suffix=''; if ($IsWin) { $suffix='.cmd' }
 $maven=Join-Path $Tools "apache-maven-3.9.9/bin/mvn$suffix"
 if (-not $IsWin) { Native 'chmod' @('+x',$maven) }
 Native $maven @('-f',(Join-Path $Root "$Project/pom.xml"),'package','-q')
}
function Start-Server {
 Build 'server'
 $env:CATALINA_HOME = Join-Path $Tools 'apache-tomcat-9.0.124'
 $env:CATALINA_BASE = Join-Path $State 'tomcat'
 foreach ($dir in @('conf','logs','temp','work','webapps')) { New-Item -ItemType Directory -Force (Join-Path $env:CATALINA_BASE $dir) | Out-Null }
 if (-not (Test-Path (Join-Path $env:CATALINA_BASE 'conf/server.xml'))) { Copy-Item (Join-Path $env:CATALINA_HOME 'conf/*') (Join-Path $env:CATALINA_BASE 'conf') -Recurse -Force }
 $path=Join-Path $env:CATALINA_BASE 'conf/server.xml'
 [xml]$xml=Get-Content $path -Raw
 $xml.Server.SetAttribute('port','-1')
 foreach ($connector in $xml.SelectNodes('//Connector')) {
  if ($connector.GetAttribute('port') -eq '8080') { $connector.SetAttribute('port','8079'); $connector.SetAttribute('address','0.0.0.0') }
 }
 $xml.Save($path)
 Copy-Item (Join-Path $Root 'server/target/TimeService.war') (Join-Path $env:CATALINA_BASE 'webapps') -Force
 Write-Host 'Open http://localhost:8079/TimeService/ . Keep this window open.'
 $suffix='.sh';if ($IsWin) { $suffix='.bat' }
 $catalina=Join-Path $env:CATALINA_HOME "bin/catalina$suffix"
 if (-not $IsWin) { Native 'chmod' @('+x',$catalina) }
 Native $catalina @('run')
}
function Start-KafkaClient($Role) {
 Get-Server
 if (-not $script:Name) { $script:Name=Read-Host 'Your name in Latin letters (unique for each participant)' }
 if ($script:Name -notmatch '^[A-Za-z0-9_-]+$') { throw 'Use a unique name with Latin letters, digits, underscore or hyphen.' }
 $classpath=(Join-Path $Tools 'client-libs/*')
 $out=Join-Path $State ('classes/' + $script:Name); New-Item -ItemType Directory -Force $out | Out-Null
 Native $script:Javac @('--release','17','-encoding','UTF-8','-cp',$classpath,'-d',$out,(Join-Path $Root 'kafka/KafkaChat.java'))
 $separator=':';if ($IsWin) { $separator=';' }
 $servers="$($script:Server):9092,$($script:Server):9094,$($script:Server):9096"
 Native $script:Java @('-Dfile.encoding=UTF-8','-Dsun.stdout.encoding=UTF-8','-Dsun.stderr.encoding=UTF-8','-Dorg.slf4j.simpleLogger.defaultLogLevel=warn','-cp',"$out$separator$classpath",'KafkaChat',$Role,$script:Name,$servers,$Group)
}
function Get-Kafka {
 $script:KafkaHome=Join-Path $Tools 'kafka_2.12-3.7.2'
 if (-not (Test-Path $script:KafkaHome)) {
  $entry=$Manifest | Where-Object name -eq 'kafka_2.12-3.7.2.tgz'
  $archive=Get-Download $entry (Join-Path $Tools 'downloads')
  Native 'tar' @('-xzf',$archive,'-C',$Tools)
 }
}
function Kafka-Admin($Class,$Arguments) {
 Native $script:Java (@('-Xmx256m','-cp',(Join-Path $script:KafkaHome 'libs/*'),$Class)+$Arguments)
}
function Start-Brokers {
 Get-Server; Get-Kafka
 $runtime=Join-Path $State 'kafka';New-Item -ItemType Directory -Force $runtime | Out-Null
 $idPath=Join-Path $runtime 'cluster-id'
 if (-not (Test-Path $idPath)) {
  $id=& $script:Java '-cp' (Join-Path $script:KafkaHome 'libs/*') 'kafka.tools.StorageTool' 'random-uuid'
  if ($LASTEXITCODE -ne 0) { throw 'Cannot create Kafka cluster ID' };Write-Utf8 $idPath ($id | Select-Object -Last 1)
 }
 for ($i=1;$i -le 3;$i++) {
  $pidPath=Join-Path $runtime "$i.pid"
  if ((Test-Path $pidPath) -and (Get-Process -Id ([int](Get-Content $pidPath)) -ErrorAction SilentlyContinue)) { continue }
  $port=9090+2*$i;$controller=$port+1
  $data=(Join-Path $runtime "data-$i").Replace('\','/')
  # Java properties files use Latin-1. Escape characters outside ASCII.
  $data=-join ($data.ToCharArray() | ForEach-Object { if ([int]$_ -gt 127) { '\u{0:x4}' -f [int]$_ } else { [string]$_ } })
  $config=@"
process.roles=broker,controller
node.id=$i
controller.quorum.voters=1@localhost:9093,2@localhost:9095,3@localhost:9097
listeners=PLAINTEXT://0.0.0.0:$port,CONTROLLER://localhost:$controller
advertised.listeners=PLAINTEXT://$($script:Server):$port
controller.listener.names=CONTROLLER
listener.security.protocol.map=CONTROLLER:PLAINTEXT,PLAINTEXT:PLAINTEXT
inter.broker.listener.name=PLAINTEXT
log.dirs=$data
num.partitions=6
default.replication.factor=3
min.insync.replicas=2
offsets.topic.replication.factor=3
transaction.state.log.replication.factor=3
transaction.state.log.min.isr=2
group.initial.rebalance.delay.ms=1000
"@
  $properties=Join-Path $runtime "$i.properties";Write-Utf8 $properties $config
  if (-not (Test-Path (Join-Path $runtime "data-$i/meta.properties"))) { Kafka-Admin 'kafka.tools.StorageTool' @('format','-t',(Get-Content $idPath),'-c',$properties) }
  $argList=@('-Xms128m','-Xmx256m','-cp',('"'+(Join-Path $script:KafkaHome 'libs/*')+'"'),'kafka.Kafka',('"'+$properties+'"'))
  $process=Start-Process -FilePath $script:Java -ArgumentList $argList -RedirectStandardOutput (Join-Path $runtime "$i.log") -RedirectStandardError (Join-Path $runtime "$i.err.log") -PassThru
  Write-Utf8 $pidPath ([string]$process.Id)
 }
 $servers="$($script:Server):9092,$($script:Server):9094,$($script:Server):9096"
 for ($attempt=0;$attempt -lt 30;$attempt++) {
  try { Kafka-Admin 'org.apache.kafka.tools.TopicCommand' @('--bootstrap-server',$servers,'--create','--if-not-exists','--topic','lab4-chat','--partitions','6','--replication-factor','3');break }
  catch { if ($attempt -eq 29) { throw };Start-Sleep -Seconds 2 }
 }
 Kafka-Admin 'org.apache.kafka.tools.TopicCommand' @('--bootstrap-server',$servers,'--describe','--topic','lab4-chat')
}
try {
 if ($Action -eq 'Setup') { Setup;exit 0 }
 Use-Java
 switch ($Action) {
  'Server' { Start-Server }
  'Client' { Get-Server;Build 'client';Native $script:Java @('-Dfile.encoding=UTF-8',"-Dlab4.baseUrl=http://$($script:Server):8079/TimeService",'-cp',(Join-Path $Root 'client/target/classes'),'lab4.client.ServiceClient') }
  'Chat' { Get-Server;Start-Process "http://$($script:Server):8079/TimeService/chat.html" }
  'Consumer' { Start-KafkaClient 'consumer' }
  'Producer' { Start-KafkaClient 'producer' }
  'BrokersStart' { Start-Brokers }
  'BrokersStop' {
   Get-ChildItem (Join-Path $State 'kafka/*.pid') -ErrorAction SilentlyContinue | ForEach-Object {
    $savedPid=[int](Get-Content $_.FullName)
    $process=Get-Process -Id $savedPid -ErrorAction SilentlyContinue
    if ($process -and $process.ProcessName -like 'java*') { Stop-Process -Id $savedPid;Wait-Process -Id $savedPid -ErrorAction SilentlyContinue }
    Remove-Item $_.FullName
   }
  }
  'Status' { Get-Server;Get-Kafka;Kafka-Admin 'kafka.admin.ConsumerGroupCommand' @('--bootstrap-server',"$($script:Server):9092,$($script:Server):9094,$($script:Server):9096",'--describe','--group',$Group,'--members','--verbose') }
  'Check' {
   Get-Server
   if (-not $WebServer) { $WebServer = $script:Server }
   if ($WebServer -notmatch '^[a-zA-Z0-9][a-zA-Z0-9.-]*$') { throw 'Enter a web server IPv4 or DNS name.' }
   $targets = @(@{Address=$WebServer;Port=8079})
   foreach ($port in @(9092,9094,9096)) { $targets += @{Address=$script:Server;Port=$port} }
   foreach ($target in $targets) {
    $tcp=New-Object Net.Sockets.TcpClient
    try { $task=$tcp.ConnectAsync($target.Address,$target.Port);if (-not $task.Wait(5000)) {throw 'timeout'};if (-not $tcp.Connected) {throw 'closed'};Write-Host "OK $($target.Address):$($target.Port)" }
    finally { $tcp.Dispose() }
   }
   $response=Invoke-WebRequest -UseBasicParsing "http://$($WebServer):8079/TimeService/api/time"
   Write-Host $response.Content
  }
  'Crash' {
   if (-not $IsWin) { throw 'On macOS use kill -9 PID for the consumer test.' }
   $consumers=Get-CimInstance Win32_Process | Where-Object { $_.Name -match '^java(w)?\.exe$' -and $_.CommandLine -match 'KafkaChat\s+consumer\s' }
   if (-not $consumers) { throw 'No Kafka consumer found.' }
   $consumers | ForEach-Object { Stop-Process -Id $_.ProcessId -Force;Write-Host "Consumer crashed: PID $($_.ProcessId)" }
  }
 }
} catch { Write-Host $_ -ForegroundColor Red;exit 1 }

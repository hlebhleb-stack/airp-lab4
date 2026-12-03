# ЛР4 АИРП для участников на Windows

В репозитории вся лабораторная работа. `server` содержит веб-сервис Jersey, время и три варианта, `client` — настольный Java-клиент, `server/web/chat.html` — WebSocket-чат, `kafka` — producer, consumers и три брокера. Общий сценарий рассчитан на Глеба с Mac и трёх участников с Windows.

## Один раз подготовить компьютер

1. Открыть https://github.com/hlebhleb-stack/airp-lab4 и выбрать Code → Download ZIP.
2. Распаковать в короткий путь, например `C:\airp4`. В этой папке должны находиться `server`, `client`, `kafka` и `windows`. Если ZIP создал дополнительную папку `airp-lab4-main`, перенести её содержимое в `C:\airp4`.
3. Открыть `windows\setup.cmd` двойным щелчком. Дождаться `Setup complete`. Скрипт установит локальный JDK 17, Maven, Tomcat 9 и библиотеки Kafka в папку `.tools`. Нужен Интернет для скачивания. Системные настройки Java скрипт не меняет. Архивы и библиотеки проверяются по контрольным суммам.
4. Если Windows покажет ошибку запуска Java или отсутствия Visual C++ Runtime, установить актуальный Microsoft Visual C++ Redistributable x64 по ссылке https://aka.ms/vs/17/release/vc_redist.x64.exe и повторить запуск.

Далее открыть обычный PowerShell. Все команды ниже выполнять из папки проекта.

```powershell
cd C:\airp4
```

Параметр `-ExecutionPolicy Bypass` разрешает запуск конкретного скрипта в этом процессе PowerShell.

## Подключиться к Глебу через Интернет

Участник использует свой аккаунт Tailscale.

1. Установить Tailscale с https://tailscale.com/download/windows и войти в свой аккаунт.
2. Принять персональную ссылку доступа к Mac, которую даст Глеб. После этого Mac появится среди доступных устройств Tailscale. Для этого сценария Глеб делится своим устройством через Machines → Share. Участники могут оставаться в своих сетях Tailscale.
3. Глеб даст адрес своего Mac, например `100.80.20.10`. Во всех командах заменить пример на реальный адрес. Адрес должен совпадать с адресом, который Глеб указал при запуске брокеров. Tailscale должен быть включён у всех.
4. Проверить подключение командой ниже. В результате нужны четыре строки OK и JSON времени.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Check -Server 100.80.20.10
```

Скрипт сохраняет адрес локально в `.windows\connection.json`. Следующие команды могут использовать сохранённый адрес. Адрес отсутствует в публичном коде и задаётся участником.

## Открыть общий WebSocket чат

Открыть в браузере адрес, заменив IP на адрес Глеба.

```text
http://100.80.20.10:8079/TimeService/chat.html
```

Или открыть через скрипт.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Chat -Server 100.80.20.10
```

Дождаться «Соединение открыто». Написать обычное сообщение. Его должны увидеть все участники, у которых открыт чат. Команды `time`, `dol`, `eu`, `calc 2+4*7`, `translate привет`, `html` проверяют примеры и варианты. `html` открывает полученный файл в новой вкладке.

## Запустить потребителя Kafka

Каждый запускает одну команду в своём PowerShell и указывает собственное имя латиницей. Например, первый участник запускает Consumer1, второй Consumer2, третий Consumer3.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Consumer -Server 100.80.20.10 -Name Consumer1
```

Имена различаются, группа у всех одинаковая — `lab4-group`. Скрипт указывает три адреса `100.80.20.10:9092,100.80.20.10:9094,100.80.20.10:9096` автоматически. Каждый адрес соответствует отдельному брокеру на Mac.

Дождаться строк `НАЗНАЧЕНЫ`. После подключения всех троих каждый должен получить две партиции. Глеб отправляет сообщения через producer, у участников печатаются сообщения с `partition` и `offset`. Producer последовательно распределяет сообщения по шести партициям, поэтому при шести сообщениях работу увидят все трое.

В одной группе сообщения распределяются между участниками. Общий браузерный WebSocket-чат рассылает текст всем вкладкам. Оба режима входят в демонстрацию.

## Показать краш потребителя

Один выбранный участник открывает второе окно PowerShell из той же папки и выполняет команду.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Crash
```

Она принудительно завершает запущенные на этом компьютере процессы `KafkaChat consumer`. Для защиты на этом компьютере должен работать один потребитель. В течение примерно 10–20 секунд два оставшихся участника увидят новые назначения — по три партиции. Глеб отправляет ещё шесть сообщений, потребители продолжают их получать. После повторного запуска отключившегося участника партиции снова распределятся на троих.

## Запустить всю лабораторную у себя отдельно

Для обычных вариантов сначала открыть первое окно PowerShell и запустить сервер. Окно оставить открытым.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Server
```

Открыть http://localhost:8079/TimeService/ . Во втором окне запустить настольный клиент на свой сервер.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Client -Server localhost
```

В клиенте выбрать время, выражение, перевод или HTML. Для подключения этого же клиента к Глебу заменить `localhost` на его адрес Tailscale. Проверочные значения — `2+4*7` даёт 30, `привет` даёт hello, `hello` даёт привет. Вариант HTML сохраняет документ и автоматически открывает его в браузере.

Для изучения кода в NetBeans открыть `server` и `client` через File → Open Project. Для Run сервера на Windows предварительно выполнить Setup. Maven-профиль выбирает PowerShell-запуск. При запросе платформы Java в NetBeans выбрать JDK 17 из `.tools\java\jdk-...`.

Полностью локальную репетицию Kafka можно выполнить на Windows. Указать localhost, открыть три потребителя в отдельных окнах и одного производителя. При первом запуске брокеров дополнительно скачивается Kafka 3.7.2 из архива Apache.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action BrokersStart -Server localhost
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Consumer -Server localhost -Name Consumer1
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Consumer -Server localhost -Name Consumer2
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Consumer -Server localhost -Name Consumer3
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action Producer -Server localhost -Name Producer
```

Команды Consumer и Producer блокируют своё окно, поэтому каждую выполнять в отдельном окне. Остановить локальные брокеры после работы.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\lab.ps1 -Action BrokersStop
```

## Если соединения нет

Если Check не видит 8079, проверить адрес, включённый Tailscale и запущенный сервер у Глеба. Если 8079 работает, а Kafka-порты закрыты, Глебу нужно запустить три брокера с адресом Tailscale. Если TCP-порты открыты, но consumer пытается обратиться к localhost, брокеры были запущены с неправильным advertised.listeners. Глеб перезапускает их через team-host.sh с сетевым адресом.

Сохранённый адрес можно заменить, указав новый `-Server`. Для перехода к локальному запуску явно указать `-Server localhost`. Producer завершается командой `/quit`, потребитель — Ctrl+C. Подключение ограничивается правилами доступа Tailscale и разрешением входящих соединений Java на машине сервера.

Документация Tailscale — https://tailscale.com/docs/install/windows и https://tailscale.com/docs/features/sharing .

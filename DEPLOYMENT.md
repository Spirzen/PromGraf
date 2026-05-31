# PromGraf — полная документация развёртывания

Документ описывает всё, что было сделано при первичном развёртывании Prometheus и Grafana в проекте `PromGraf`: структура файлов, выполненные команды, порты, подключение и инструкция для повторного развёртывания с нуля.

**Дата развёртывания:** 31 мая 2026  
**ОС:** Windows 10 (win32 10.0.26200)  
**Shell:** PowerShell  
**Рабочая директория:** `f:\Projects\DevOps\PromGraf`

---

## Содержание

1. [Краткая сводка](#краткая-сводка)
2. [Структура проекта](#структура-проекта)
3. [Порты и доступ](#порты-и-доступ)
4. [Хронология действий (полный лог)](#хронология-действий-полный-лог)
5. [Выполненные команды](#выполненные-команды)
6. [Созданные YAML-файлы](#созданные-yaml-файлы)
7. [Развёртывание с нуля](#развёртывание-с-нуля)
8. [Ежедневное использование](#ежедневное-использование)
9. [Подключение и проверка](#подключение-и-проверка)
10. [Устранение неполадок](#устранение-неполадок)
11. [Добавление метрик Windows](#добавление-метрик-windows)
12. [Русификация Grafana](#русификация-grafana)

---

## Краткая сводка

| Параметр | Значение |
|----------|----------|
| Способ развёртывания | Docker Compose |
| Prometheus (внешний порт) | **9189** → внутренний 9090 |
| Grafana (внешний порт) | **8347** → внутренний 3000 |
| Образ Prometheus | `prom/prometheus:v2.53.0` |
| Образ Grafana | `grafana/grafana:12.0.0` |
| Контейнер Prometheus | `promgraf-prometheus` |
| Контейнер Grafana | `promgraf-grafana` |
| Docker network | `promgraf_default` |
| Volume Prometheus | `promgraf_prometheus_data` |
| Volume Grafana | `promgraf_grafana_data` |
| Логин Grafana | `admin` / `admin` |
| Источник данных Grafana | Prometheus (настроен автоматически) |
| windows_exporter (Windows-хост) | порт **9182**, endpoint `/metrics` |
| Prometheus job для Windows | `windows` → `host.docker.internal:9182` |
| Grafana dashboard Windows | папка **Windows** → «Windows Exporter Dashboard» |
| Язык интерфейса Grafana | **ru-RU** (`GF_USERS_DEFAULT_LANGUAGE`, образ **12.0+**) |

Порты **9189** и **8347** выбраны намеренно — стандартные порты **3000**, **5000**, **5001**, **5002** на машине пользователя уже заняты.  
Порт **9182** для `windows_exporter` — тоже нестандартный, чтобы не пересекаться с типичными dev-портами.

---

## Структура проекта

```
PromGraf/
├── docker-compose.yml
├── DEPLOYMENT.md
├── .gitignore
├── prometheus/
│   └── prometheus.yml
├── grafana/
│   └── provisioning/
│       ├── datasources/
│       │   └── datasource.yml
│       └── dashboards/
│           ├── default.yml
│           └── json/
│               └── windows-exporter.json
├── scripts/
│   └── install-windows-exporter.ps1
└── tools/                                 ← скачанный windows_exporter (в .gitignore)
    └── windows_exporter-0.31.6-amd64.exe
```

---

## Порты и доступ

### Веб-интерфейсы

| Сервис | URL | Назначение |
|--------|-----|------------|
| Grafana | http://localhost:8347 | Дашборды, визуализация метрик |
| Prometheus | http://localhost:9189 | Запросы PromQL, targets, конфиг |
| windows_exporter | http://localhost:9182/metrics | Метрики Windows-хоста (Prometheus format) |

### Учётные данные Grafana

- **URL:** http://localhost:8347
- **Логин:** `admin`
- **Пароль:** `admin`

> При первом входе Grafana может предложить сменить пароль — это стандартное поведение.

### Внутренняя сеть Docker

Внутри Docker Compose контейнеры обращаются друг к другу по именам сервисов:

- Grafana → Prometheus: `http://prometheus:9090`
- Prometheus UI внутри контейнера: `http://localhost:9090`

Снаружи (с хоста Windows) используются порты **9189** и **8347**.

---

## Хронология действий (полный лог)

### Шаг 1. Проверка окружения

1. Проект `PromGraf` был пустым — готовых конфигураций не было.
2. Проверена доступность Docker и Docker Compose.

### Шаг 2. Создание конфигурационных файлов

Созданы три файла:

1. **`docker-compose.yml`** — описание сервисов Prometheus и Grafana, порты, volumes, переменные окружения.
2. **`prometheus/prometheus.yml`** — минимальная конфигурация scrape (сбор метрик самого Prometheus).
3. **`grafana/provisioning/datasources/datasource.yml`** — автоматическое подключение Prometheus как datasource в Grafana.

### Шаг 3. Первый запуск (неудачный)

Команда `docker compose up -d` завершилась с ошибкой:

```
unable to get image 'grafana/grafana:11.2.0': request returned Internal Server Error
for API route ... check if the server supports the requested API version
```

**Причина:** Docker Desktop в тот момент ещё не был полностью готов (временная ошибка API).

### Шаг 4. Диагностика Docker

Выполнены команды проверки:

- `docker info` — клиент Docker доступен
- `docker ps` — daemon ответил, контейнеров не было

### Шаг 5. Повторный запуск (успешный)

Повторная команда `docker compose up -d`:

- Скачаны образы `prom/prometheus:v2.53.0` и `grafana/grafana:11.2.0`
- Создана сеть `promgraf_default`
- Созданы volumes `promgraf_prometheus_data`, `promgraf_grafana_data`
- Запущены контейнеры `promgraf-prometheus` и `promgraf-grafana`

### Шаг 6. Проверка работоспособности

- `docker compose ps` — оба контейнера в статусе `Up`
- Health check Prometheus: HTTP **200** на `http://localhost:9189/-/healthy`
- Health check Grafana: JSON `{"database":"ok","version":"11.2.0",...}` на `http://localhost:8347/api/health`

---

## Выполненные команды

Ниже — все команды, которые выполнялись в процессе развёртывания, в хронологическом порядке.

### 1. Проверка версий Docker

```powershell
docker --version 2>&1; docker compose version 2>&1
```

**Результат:**

```
Docker version 27.4.0, build bde2b89
Docker Compose version v2.31.0-desktop.2
```

### 2. Первый запуск стека (ошибка)

```powershell
cd f:\Projects\DevOps\PromGraf
docker compose up -d
```

**Результат:** exit code 1 — Internal Server Error при pull образа Grafana.

### 3. Диагностика Docker daemon

```powershell
docker info 2>&1 | Select-Object -First 20
```

**Результат:** клиент Docker 27.4.0, context `desktop-linux`, плагины compose/buildx доступны.

```powershell
docker ps 2>&1
```

**Результат:** пустой список контейнеров — daemon работает.

### 4. Повторный запуск стека (успех)

```powershell
cd f:\Projects\DevOps\PromGraf
docker compose up -d
```

**Результат:** exit code 0. Образы скачаны, контейнеры созданы и запущены:

```
Network promgraf_default       Created
Volume promgraf_grafana_data   Created
Volume promgraf_prometheus_data Created
Container promgraf-prometheus  Started
Container promgraf-grafana     Started
```

### 5. Проверка статуса контейнеров

```powershell
docker compose ps
```

**Результат:**

```
NAME                  IMAGE                     STATUS         PORTS
promgraf-grafana      grafana/grafana:11.2.0    Up             0.0.0.0:8347->3000/tcp
promgraf-prometheus   prom/prometheus:v2.53.0   Up             0.0.0.0:9189->9090/tcp
```

### 6. Health check (первая попытка — PowerShell alias)

```powershell
docker compose ps; curl -s -o NUL -w "Prometheus: %{http_code}`n" http://localhost:9189/-/healthy; curl -s -o NUL -w "Grafana: %{http_code}`n" http://localhost:8347/api/health
```

**Примечание:** в PowerShell `curl` — это alias для `Invoke-WebRequest`, поэтому команда с флагами `-s -o -w` не сработала. Контейнеры при этом были в статусе `Up`.

### 7. Health check (корректная команда для Windows)

```powershell
curl.exe -s -o NUL -w "Prometheus: %{http_code}\n" http://localhost:9189/-/healthy
curl.exe -s http://localhost:8347/api/health
```

**Результат:**

```
Prometheus: 200
{
  "database": "ok",
  "version": "11.2.0",
  "commit": "2a88694fd3ced0335bf3726cc5d0adc2d1858855"
}
```

### Альтернатива health check в PowerShell (без curl.exe)

```powershell
Invoke-WebRequest -Uri http://localhost:9189/-/healthy -UseBasicParsing | Select-Object StatusCode
Invoke-WebRequest -Uri http://localhost:8347/api/health -UseBasicParsing | Select-Object Content
```

---

## Созданные YAML-файлы

### 1. `docker-compose.yml`

Корневой файл оркестрации. Определяет два сервиса, порты, volumes и зависимости.

```yaml
services:
  prometheus:
    image: prom/prometheus:v2.53.0
    container_name: promgraf-prometheus
    restart: unless-stopped
    extra_hosts:
      - "host.docker.internal:host-gateway"
    ports:
      - "9189:9090"
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prometheus_data:/prometheus
    command:
      - --config.file=/etc/prometheus/prometheus.yml
      - --storage.tsdb.path=/prometheus
      - --web.enable-lifecycle

  grafana:
    image: grafana/grafana:12.0.0
    container_name: promgraf-grafana
    restart: unless-stopped
    ports:
      - "8347:3000"
    environment:
      GF_SECURITY_ADMIN_USER: admin
      GF_SECURITY_ADMIN_PASSWORD: admin
      GF_USERS_ALLOW_SIGN_UP: "false"
      GF_USERS_DEFAULT_LANGUAGE: ru-RU
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
    depends_on:
      - prometheus

volumes:
  prometheus_data:
  grafana_data:
```

**Ключевые решения:**

| Параметр | Значение | Зачем |
|----------|----------|-------|
| `9189:9090` | Prometheus снаружи на 9189 | Нестандартный порт, не конфликтует с 3000/5000–5002 |
| `8347:3000` | Grafana снаружи на 8347 | То же |
| `restart: unless-stopped` | Автоперезапуск | Контейнеры поднимаются после перезагрузки Docker |
| `prometheus_data` volume | Персистентность TSDB | Метрики сохраняются между перезапусками |
| `grafana_data` volume | Персистентность Grafana | Дашборды и настройки сохраняются |
| `--web.enable-lifecycle` | Reload конфига | Можно перезагрузить конфиг без рестарта контейнера |
| `extra_hosts: host.docker.internal` | Доступ к Windows-хосту | Prometheus в Docker может scrape `windows_exporter` на хосте |
| `depends_on: prometheus` | Порядок старта | Grafana стартует после Prometheus |
| `GF_USERS_ALLOW_SIGN_UP: "false"` | Без регистрации | Только admin-вход |
| `GF_USERS_DEFAULT_LANGUAGE: ru-RU` | Русский интерфейс | Правильная переменная для `[users].default_language` |
| `grafana/grafana:12.0.0` | Образ Grafana 12 | В 11.2 нет `ru-RU` в `/public/locales/` — русский недоступен |

---

### 2. `prometheus/prometheus.yml`

Минимальная конфигурация Prometheus — scrape самого себя.

```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: prometheus
    static_configs:
      - targets:
          - localhost:9090

  - job_name: windows
    static_configs:
      - targets:
          - host.docker.internal:9182
    relabel_configs:
      - source_labels: [__address__]
        target_label: instance
        replacement: windows-host
```

**Пояснения:**

- `scrape_interval: 15s` — опрос targets каждые 15 секунд.
- `evaluation_interval: 15s` — пересчёт alerting rules каждые 15 секунд.
- `job_name: prometheus` — job для сбора метрик самого Prometheus.
- `localhost:9090` — внутри контейнера Prometheus слушает на порту 9090.
- `job_name: windows` — job для сбора метрик Windows через `windows_exporter`.
- `host.docker.internal:9182` — адрес Windows-хоста из Docker-контейнера; порт 9182 — где слушает `windows_exporter`.

**Как добавить свой сервис для мониторинга** — дописать новый блок в `scrape_configs`:

```yaml
  - job_name: my-app
    static_configs:
      - targets:
          - host.docker.internal:8080   # сервис на хосте Windows
```

После изменения:

```powershell
docker compose restart prometheus
```

Или (благодаря `--web.enable-lifecycle`):

```powershell
curl.exe -X POST http://localhost:9189/-/reload
```

---

### 3. `grafana/provisioning/datasources/datasource.yml`

Автоматическое подключение Prometheus при старте Grafana.

```yaml
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    uid: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: false
```

**Пояснения:**

- `access: proxy` — Grafana проксирует запросы к Prometheus (браузер не обращается к Prometheus напрямую).
- `url: http://prometheus:9090` — имя сервиса из `docker-compose.yml`, порт внутри Docker-сети.
- `uid: prometheus` — фиксированный UID datasource; нужен для автоподключения provisioned-дашбордов.
- `isDefault: true` — datasource выбран по умолчанию при создании панелей.
- `editable: false` — datasource нельзя случайно изменить через UI.

---

### 4. `grafana/provisioning/dashboards/default.yml`

Провайдер file-based dashboards — Grafana автоматически подхватывает JSON из папки `json/`.

```yaml
apiVersion: 1

providers:
  - name: default
    orgId: 1
    folder: Windows
    type: file
    disableDeletion: false
    updateIntervalSeconds: 30
    allowUiUpdates: true
    options:
      path: /etc/grafana/provisioning/dashboards/json
```

**Пояснения:**

- `folder: Windows` — все дашборды из этой папки попадают в Grafana-папку **Windows**.
- `updateIntervalSeconds: 30` — Grafana перечитывает JSON каждые 30 секунд.
- `allowUiUpdates: true` — можно править дашборд в UI (изменения могут перезаписаться при reload файла).

---

### 5. `grafana/provisioning/dashboards/json/windows-exporter.json`

Готовый дашборд **Windows Exporter Dashboard** (Grafana.com ID **14694**), адаптированный под datasource `prometheus`.

Файл большой (~150 KB), в репозитории хранится целиком. При provisioning все ссылки `${DS_PROMETHEUS}` заменены на:

```json
"datasource": {"type": "prometheus", "uid": "prometheus"}
```

---

### 6. `scripts/install-windows-exporter.ps1`

Скрипт установки/запуска [windows_exporter](https://github.com/prometheus-community/windows_exporter) на Windows-хосте.

**Режимы:**

| Режим | Команда | Требования | Поведение |
|-------|---------|------------|-----------|
| `Service` | `.\install-windows-exporter.ps1 -Mode Service` | PowerShell от администратора | MSI, Windows-сервис, автозапуск |
| `Portable` | `.\install-windows-exporter.ps1 -Mode Portable` | Обычный пользователь | Скачивает exe в `tools/`, запускает процесс |

**Версия по умолчанию:** `0.31.6`, порт **9182**.

---

## Развёртывание с нуля

### Предварительные требования

1. **Docker Desktop** установлен и запущен (Windows).
2. Порты **9189** и **8347** свободны на хосте.
3. Git или копия проекта в `f:\Projects\DevOps\PromGraf`.

### Шаги

```powershell
# 1. Перейти в директорию проекта
cd f:\Projects\DevOps\PromGraf

# 2. Убедиться, что Docker работает
docker --version
docker compose version
docker ps

# 3. Скачать образы и запустить контейнеры
docker compose up -d

# 4. Проверить статус
docker compose ps

# 5. Проверить health
curl.exe -s -o NUL -w "Prometheus: %{http_code}\n" http://localhost:9189/-/healthy
curl.exe -s http://localhost:8347/api/health

# 6. Открыть в браузере
start http://localhost:8347      # Grafana
start http://localhost:9189      # Prometheus
```

### Полная переустановка (с удалением данных)

```powershell
cd f:\Projects\DevOps\PromGraf

# Остановить и удалить контейнеры + volumes (ВСЕ данные будут удалены!)
docker compose down -v

# Запустить заново
docker compose up -d
```

### Переустановка без потери данных

```powershell
cd f:\Projects\DevOps\PromGraf

docker compose down
docker compose up -d
```

Volumes `promgraf_prometheus_data` и `promgraf_grafana_data` сохранятся.

---

## Ежедневное использование

### Запуск

```powershell
cd f:\Projects\DevOps\PromGraf
docker compose up -d
```

### Остановка

```powershell
docker compose stop
```

### Остановка и удаление контейнеров

```powershell
docker compose down
```

### Просмотр логов

```powershell
# все сервисы
docker compose logs -f

# только Prometheus
docker compose logs -f prometheus

# только Grafana
docker compose logs -f grafana
```

### Перезапуск одного сервиса

```powershell
docker compose restart prometheus
docker compose restart grafana
```

### Обновление образов

```powershell
docker compose pull
docker compose up -d
```

### Просмотр volumes

```powershell
docker volume ls | Select-String promgraf
```

---

## Подключение и проверка

### Grafana

1. Открыть http://localhost:8347
2. Войти: `admin` / `admin`
3. Перейти: **Connections → Data sources** — должен быть **Prometheus** (Default)
4. Создать дашборд: **Dashboards → New → New dashboard → Add visualization**
5. В Query выбрать datasource **Prometheus**, пример запроса:

   ```promql
   up
   ```

   Должен вернуть `up{job="prometheus"} 1` и `up{job="windows"} 1`.

### Grafana — Windows dashboard

1. **Dashboards → Windows → Windows Exporter Dashboard**
2. Если папка пустая — см. [Папка Windows в Grafana пустая](#папка-windows-в-grafana-пустая)

### Prometheus

1. Открыть http://localhost:9189
2. **Status → Targets** — targets `prometheus` и `windows` должны быть **UP**
3. **Graph** — выполнить запрос `up` или `windows_cpu_time_total`

### Проверка связи Grafana → Prometheus

В Grafana: **Connections → Data sources → Prometheus → Save & test**  
Ожидаемый результат: **"Successfully queried the Prometheus API."**

---

## Устранение неполадок

### Docker не отвечает при первом `docker compose up -d`

**Симптом:** `Internal Server Error for API route`

**Решение:**
1. Убедиться, что Docker Desktop полностью запущен (иконка в трее зелёная).
2. Подождать 30–60 секунд после старта Docker Desktop.
3. Повторить: `docker compose up -d`

### Порт занят

**Симптом:** `Bind for 0.0.0.0:9189 failed: port is already allocated`

**Решение:** изменить внешний порт в `docker-compose.yml`:

```yaml
ports:
  - "НОВЫЙ_ПОРТ:9090"   # для prometheus
  - "НОВЫЙ_ПОРТ:3000"    # для grafana
```

Затем:

```powershell
docker compose down
docker compose up -d
```

### Grafana на английском, нет русского в профиле

**Причины:**
1. Образ Grafana **11.2** — в нём нет файлов `ru-RU` (русский не появится в списке языков).
2. Неверная переменная `GF_DEFAULT_LOCALE` вместо `GF_USERS_DEFAULT_LANGUAGE`.

**Решение:** см. раздел [Русификация Grafana](#русификация-grafana) — обновить до `grafana/grafana:12.0.0`, выставить `GF_USERS_DEFAULT_LANGUAGE=ru-RU`, `docker compose up -d grafana`, затем `Ctrl+F5`.

### curl не работает в PowerShell

**Симптом:** ошибки `Invoke-WebRequest` / `SessionVariable`

**Причина:** `curl` в PowerShell — alias для `Invoke-WebRequest`.

**Решение:** использовать `curl.exe` или `Invoke-WebRequest`:

```powershell
curl.exe -s http://localhost:9189/-/healthy
Invoke-WebRequest http://localhost:8347/api/health -UseBasicParsing
```

### Grafana не видит Prometheus

1. Проверить, что Prometheus запущен: `docker compose ps`
2. Проверить логи Grafana: `docker compose logs grafana`
3. Убедиться, что в `datasource.yml` URL = `http://prometheus:9090` (не `localhost`)
4. Перезапустить Grafana: `docker compose restart grafana`

### Контейнер перезапускается

```powershell
docker compose logs prometheus
docker compose logs grafana
```

Частая причина — синтаксическая ошибка в `prometheus.yml`. Проверить YAML-валидатором.

### Папка Windows в Grafana пустая

**Симптом:** в **Dashboards → Windows** есть папка, но дашбордов нет.

**Причина (была обнаружена):** файл `windows-exporter.json` сохранён с UTF-8 BOM. Grafana в логах пишет:

```
failed to load dashboard from .../windows-exporter.json
error="invalid character 'ï' looking for beginning of value"
```

**Решение:** пересохранить JSON без BOM и перезапустить Grafana:

```powershell
$path = "f:\Projects\DevOps\PromGraf\grafana\provisioning\dashboards\json\windows-exporter.json"
$content = [System.IO.File]::ReadAllText($path)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($path, $content, $utf8NoBom)

cd f:\Projects\DevOps\PromGraf
docker compose restart grafana
```

Проверить логи:

```powershell
docker compose logs grafana --since 2m | Select-String "provisioning.dashboard|failed to load"
```

Ожидается: `starting to provision dashboards` → `finished to provision dashboards` **без** `failed to load`.

### Target `windows` = DOWN в Prometheus

1. Проверить, что `windows_exporter` запущен:

   ```powershell
   curl.exe -s -o NUL -w "exporter: %{http_code}\n" http://localhost:9182/metrics
   ```

   Ожидается `exporter: 200`.

2. Если не отвечает — запустить exporter:

   ```powershell
   cd f:\Projects\DevOps\PromGraf
   .\scripts\install-windows-exporter.ps1 -Mode Portable
   ```

3. Перезагрузить конфиг Prometheus:

   ```powershell
   curl.exe -X POST http://localhost:9189/-/reload
   ```

4. Проверить targets: http://localhost:9189/targets — job `windows` должен быть **UP**.

### windows_exporter пропал после перезагрузки ПК

**Причина:** использовался режим `Portable` — процесс не переживает reboot.

**Решение:** установить как Windows-сервис (PowerShell от администратора):

```powershell
cd f:\Projects\DevOps\PromGraf
.\scripts\install-windows-exporter.ps1 -Mode Service
```

---

## Добавление метрик Windows

Этот раздел описывает всё, что было сделано **после** первичного развёртывания Prometheus + Grafana: подключение метрик Windows-хоста, настройку scrape, дашборд и проблемы, с которыми столкнулись.

### Зачем это нужно

Prometheus и Grafana в Docker сами по себе **не видят** CPU, RAM, диски и сеть Windows-хоста. Для этого на Windows ставится отдельный агент — **windows_exporter** (ранее wmi_exporter). Он:

- читает метрики Windows через WMI/Performance Counters;
- отдаёт их по HTTP на `/metrics` в формате Prometheus;
- Prometheus периодически опрашивает этот endpoint и сохраняет данные;
- Grafana строит графики из Prometheus.

### Схема после добавления Windows

```
Windows Host
├── windows_exporter :9182/metrics
│
├── Docker
│   ├── Prometheus :9189  ──scrape──► host.docker.internal:9182
│   └── Grafana :8347     ──query───► Prometheus
│
└── Браузер
    ├── http://localhost:9189  (Prometheus UI)
    └── http://localhost:8347  (Grafana → Dashboards → Windows)
```

### Что было изменено в проекте

| Файл | Изменение |
|------|-----------|
| `prometheus/prometheus.yml` | Добавлен job `windows` → `host.docker.internal:9182` |
| `docker-compose.yml` | Добавлен `extra_hosts: host.docker.internal:host-gateway` для Prometheus |
| `grafana/provisioning/datasources/datasource.yml` | Добавлен `uid: prometheus` для связи с дашбордами |
| `grafana/provisioning/dashboards/default.yml` | **Создан** — провайдер dashboards в папку Windows |
| `grafana/provisioning/dashboards/json/windows-exporter.json` | **Создан** — дашборд Grafana.com ID 14694 |
| `scripts/install-windows-exporter.ps1` | **Создан** — установка/запуск windows_exporter |
| `.gitignore` | **Создан** — исключает `tools/` (скачанные бинарники) |

---

### Хронология: как добавляли метрики Windows

#### Шаг 1. Выбор инструмента

Выбран **windows_exporter v0.31.6** — стандартный Prometheus-exporter для Windows.

- GitHub: https://github.com/prometheus-community/windows_exporter
- Порт: **9182** (нестандартный, не пересекается с 3000/5000–5002)
- Endpoint: `http://localhost:9182/metrics`

#### Шаг 2. Обновление конфигурации Prometheus

В `prometheus/prometheus.yml` добавлен scrape job:

```yaml
  - job_name: windows
    static_configs:
      - targets:
          - host.docker.internal:9182
    relabel_configs:
      - source_labels: [__address__]
        target_label: instance
        replacement: windows-host
```

`host.docker.internal` — специальное имя Windows-хоста **изнутри Docker-контейнера**. Prometheus работает в Linux-контейнере, а exporter — на Windows снаружи.

В `docker-compose.yml` для сервиса `prometheus` добавлено:

```yaml
extra_hosts:
  - "host.docker.internal:host-gateway"
```

Это гарантирует резолв `host.docker.internal` на Docker Desktop.

#### Шаг 3. Скрипт установки windows_exporter

Создан `scripts/install-windows-exporter.ps1` с двумя режимами:

- **Service** — MSI + Windows-сервис (нужен admin, переживает reboot)
- **Portable** — скачивает exe в `tools/` и запускает процесс (быстрый старт без admin)

#### Шаг 4. Первый запуск скрипта (ошибка кодировки)

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install-windows-exporter.ps1 -Mode Portable
```

**Результат:** exit code 1, ошибка парсера PowerShell:

```
TerminatorExpectedAtEndOfString
```

**Причина:** в первой версии скрипта были русские строки в `Write-Host`, файл сохранился с некорректной кодировкой для PowerShell 5.1.

**Исправление:** переписали все сообщения в скрипте на ASCII/английский.

#### Шаг 5. Повторный запуск скрипта (успех)

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install-windows-exporter.ps1 -Mode Portable
```

**Результат:**

```
=== windows_exporter v0.31.6 port 9182 ===
Downloading https://github.com/.../windows_exporter-0.31.6-amd64.exe ...
Starting windows_exporter on :9182 ...
OK: windows_exporter portable mode on http://localhost:9182/metrics
```

Проверка:

```powershell
curl.exe -s -o NUL -w "exporter: %{http_code}\n" http://localhost:9182/metrics
```

Ожидается: `exporter: 200`.

#### Шаг 6. Перезапуск Docker-стека и reload Prometheus

```powershell
cd f:\Projects\DevOps\PromGraf
docker compose up -d
curl.exe -X POST http://localhost:9189/-/reload
```

Контейнер Prometheus пересоздан (подхватил `extra_hosts` и новый `prometheus.yml`).

#### Шаг 7. Проверка targets в Prometheus

Через ~20 секунд (scrape interval 15s):

```
prometheus  up
windows     up
```

Проверка наличия метрик:

```powershell
curl.exe -s "http://localhost:9189/api/v1/label/__name__/values"
```

В ответе ~113 метрик с префиксом `windows_` (CPU, disk, memory, net и т.д.).

Примеры имён:

```
windows_cpu_time_total
windows_logical_disk_free_bytes
windows_os_physical_memory_free_bytes
windows_net_bytes_received_total
```

#### Шаг 8. Добавление Grafana-дашборда

1. Скачан JSON дашборда с Grafana.com (ID **14694**):

   ```
   https://grafana.com/api/dashboards/14694/revisions/latest/download
   ```

2. Создан провайдер `grafana/provisioning/dashboards/default.yml` (папка **Windows**).

3. JSON сохранён как `grafana/provisioning/dashboards/json/windows-exporter.json`.

4. В JSON заменены ссылки на datasource:
   - `${DS_PROMETHEUS}` → `{"type": "prometheus", "uid": "prometheus"}`
   - удалены блоки `__inputs` и `__requires`

5. В `datasource.yml` добавлен `uid: prometheus`.

#### Шаг 9. Проблема: папка Windows пустая в Grafana

**Симптом:** пользователь видит папку **Dashboards → Windows**, но внутри нет дашбордов.

**Диагностика:**

```powershell
docker compose logs grafana --tail 200 | Select-String "failed to load|provisioning.dashboard"
```

**Ошибка в логах:**

```
failed to load dashboard from .../windows-exporter.json
error="invalid character 'ï' looking for beginning of value"
```

**Причина:** файл `windows-exporter.json` был сохранён PowerShell-командой `Set-Content -Encoding UTF8`, что в Windows добавляет **UTF-8 BOM** (байты `EF BB BF`). Grafana не может распарсить JSON с BOM.

**Исправление:**

```powershell
$path = "f:\Projects\DevOps\PromGraf\grafana\provisioning\dashboards\json\windows-exporter.json"
$content = [System.IO.File]::ReadAllText($path)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($path, $content, $utf8NoBom)

cd f:\Projects\DevOps\PromGraf
docker compose restart grafana
```

**Результат после исправления:** в логах Grafana:

```
starting to provision dashboards
finished to provision dashboards
```

Без строк `failed to load`. Дашборд **Windows Exporter Dashboard** появляется в папке **Windows**.

---

### Пошаговая инструкция: добавить метрики Windows с нуля

Если разворачиваете на новой машине или после `git clone`:

```powershell
# 1. Перейти в проект
cd f:\Projects\DevOps\PromGraf

# 2. Запустить Prometheus + Grafana (если ещё не запущены)
docker compose up -d

# 3. Установить windows_exporter на Windows-хост
# Вариант A — быстро, без admin (не переживает reboot):
.\scripts\install-windows-exporter.ps1 -Mode Portable

# Вариант B — постоянный сервис (PowerShell от администратора):
.\scripts\install-windows-exporter.ps1 -Mode Service

# 4. Проверить, что exporter отдаёт метрики
curl.exe -s -o NUL -w "exporter: %{http_code}\n" http://localhost:9182/metrics

# 5. Применить конфиг Prometheus
curl.exe -X POST http://localhost:9189/-/reload

# 6. Проверить targets (через 15–30 сек)
start http://localhost:9189/targets
# Ожидается: job "windows" = UP

# 7. Открыть Grafana
start http://localhost:8347
# Dashboards → Windows → Windows Exporter Dashboard
```

---

### Команды, выполненные при добавлении Windows

```powershell
# Установка windows_exporter (первая попытка — ошибка кодировки скрипта)
powershell -ExecutionPolicy Bypass -File .\scripts\install-windows-exporter.ps1 -Mode Portable

# Исправление скрипта, повторный запуск — успех
powershell -ExecutionPolicy Bypass -File .\scripts\install-windows-exporter.ps1 -Mode Portable

# Перезапуск стека
cd f:\Projects\DevOps\PromGraf
docker compose up -d

# Reload конфига Prometheus
curl.exe -X POST http://localhost:9189/-/reload

# Проверка targets
curl.exe -s "http://localhost:9189/api/v1/targets"

# Проверка метрик Windows в Prometheus
curl.exe -s "http://localhost:9189/api/v1/label/__name__/values"

# Примеры запросов
curl.exe -s "http://localhost:9189/api/v1/query?query=up{job=\"windows\"}"
curl.exe -s http://localhost:9182/metrics

# Диагностика пустой папки Windows в Grafana
docker compose logs grafana --tail 200

# Исправление BOM в dashboard JSON
$path = "f:\Projects\DevOps\PromGraf\grafana\provisioning\dashboards\json\windows-exporter.json"
$content = [System.IO.File]::ReadAllText($path)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($path, $content, $utf8NoBom)

# Перезапуск Grafana после исправления
docker compose restart grafana
docker compose logs grafana --since 2m
```

---

### Как пользоваться метриками Windows

#### Prometheus (http://localhost:9189)

**Status → Targets** — job `windows` должен быть **UP**.

**Graph** — примеры PromQL:

```promql
up{job="windows"}
windows_cpu_time_total
windows_logical_disk_free_bytes
rate(windows_net_bytes_received_total[5m])
```

#### Grafana (http://localhost:8347)

1. **Dashboards → Windows → Windows Exporter Dashboard** — готовые панели CPU/RAM/диск/сеть.
2. **Explore** (компас слева) — ad-hoc запросы к Prometheus.
3. **Connections → Data sources → Prometheus → Save & test** — проверка связи.

#### После перезагрузки Windows

Если использовался `-Mode Portable`:

```powershell
cd f:\Projects\DevOps\PromGraf
.\scripts\install-windows-exporter.ps1 -Mode Portable
curl.exe -X POST http://localhost:9189/-/reload
```

Если установлен `-Mode Service` — exporter стартует автоматически.

---

### Сводка проблем и решений (Windows)

| # | Проблема | Симптом | Решение |
|---|----------|---------|---------|
| 1 | Кодировка PowerShell-скрипта | `TerminatorExpectedAtEndOfString` при запуске install-скрипта | Переписать сообщения скрипта без кириллицы / сохранить в UTF-8 без BOM |
| 2 | UTF-8 BOM в dashboard JSON | Папка Windows пустая; в логах `invalid character 'ï'` | Пересохранить JSON через `[System.IO.File]::WriteAllText` с `UTF8Encoding($false)` |
| 3 | Portable exporter после reboot | Target `windows` = DOWN | Запустить скрипт снова или установить `-Mode Service` |
| 4 | Prometheus не видит хост | Target DOWN, exporter работает | Проверить `extra_hosts` в docker-compose и `host.docker.internal:9182` в prometheus.yml |
| 5 | curl в PowerShell | Ошибки `Invoke-WebRequest` | Использовать `curl.exe`, не `curl` |

---

## Схема архитектуры

```
┌──────────────────────────────────────────────────────────────┐
│  Windows Host                                                │
│                                                              │
│  windows_exporter ──► http://localhost:9182/metrics          │
│                                                              │
│  Браузер ──► http://localhost:8347 ──► Grafana :3000        │
│  Браузер ──► http://localhost:9189 ──► Prometheus :9090     │
│                                                              │
│  ┌─────────────── Docker Network: promgraf_default ─────────┐│
│  │                                                          ││
│  │  ┌──────────────────┐    ┌───────────────────────────┐   ││
│  │  │ promgraf-grafana │───►│ promgraf-prometheus       │   ││
│  │  │  grafana:12.0.0  │    │  prom/prometheus          │   ││
│  │  │  port 8347→3000  │    │  port 9189→9090           │   ││
│  │  └────────┬─────────┘    └─────────────┬─────────────┘   ││
│  │           │                            │                 ││
│  │    grafana_data                 prometheus_data          ││
│  │    (volume)                     (volume)                 ││
│  │                            scrape via                    ││
│  │                     host.docker.internal:9182 ───────────┼┼──► windows_exporter
│  └──────────────────────────────────────────────────────────┘│
└──────────────────────────────────────────────────────────────┘
```

---

## Русификация Grafana

Grafana поддерживает локализацию интерфейса. В проекте включён **русский язык по умолчанию** (`ru-RU`).

Этот раздел описывает полный путь: первая попытка, симптомы, диагностику, найденные причины, исправления и итоговую конфигурацию.

---

### Зачем это нужно

По умолчанию Grafana на английском. Для удобства работы на русском языке нужно:

1. Использовать образ Grafana, **в котором есть файлы перевода** `ru-RU`.
2. Задать **правильную** переменную окружения для языка по умолчанию.

Без обоих условий интерфейс останется на английском, а «Русский» не появится в профиле.

---

### Что было изменено в проекте

| Файл | Было | Стало |
|------|------|-------|
| `docker-compose.yml` → `grafana.image` | `grafana/grafana:11.2.0` | `grafana/grafana:12.0.0` |
| `docker-compose.yml` → env | `GF_DEFAULT_LOCALE: ru-RU` (неверно) | `GF_USERS_DEFAULT_LANGUAGE: ru-RU` |
| `DEPLOYMENT.md` | — | Добавлен этот раздел |

Другие файлы (provisioning, dashboards, prometheus) **не менялись** — русификация затрагивает только сервис Grafana.

---

### Хронология: как добавляли русификацию

#### Шаг 1. Первая попытка (неудачная)

Пользователь попросил русифицировать Grafana. В `docker-compose.yml` добавили:

```yaml
GF_DEFAULT_LOCALE: ru-RU
```

Grafana пересоздали:

```powershell
cd f:\Projects\DevOps\PromGraf
docker compose up -d grafana
```

Проверили переменную:

```powershell
docker exec promgraf-grafana printenv GF_DEFAULT_LOCALE
# ru-RU  ← переменная в контейнере есть
```

**Симптом:** интерфейс остался на английском. В профиле пользователя **нет пункта «Русский»** в списке языков.

#### Шаг 2. Диагностика — переменная окружения

Изучили документацию Grafana и `conf/defaults.ini`. Язык по умолчанию задаётся в секции **`[users]`**, параметр **`default_language`**.

Правило преобразования env-переменных Grafana:

```
[users].default_language  →  GF_USERS_DEFAULT_LANGUAGE
```

**Вывод:** `GF_DEFAULT_LOCALE` — **несуществующая** настройка. Grafana её игнорирует. Переменная могла быть в `printenv`, но на конфиг не влияла.

#### Шаг 3. Диагностика — файлы локалей в образе

Проверили, какие языки реально включены в Docker-образ:

```powershell
docker run --rm --entrypoint ls grafana/grafana:11.2.0 /usr/share/grafana/public/locales/
```

**Результат для Grafana 11.2.0:**

```
de-DE
en-US
es-ES
fr-FR
pt-BR
zh-Hans
```

Папки **`ru-RU` нет**. Поэтому русский язык не появлялся в UI — Grafana просто нечего подгружать.

Для сравнения проверили Grafana 12.0.0:

```powershell
docker run --rm --entrypoint ls grafana/grafana:12.0.0 /usr/share/grafana/public/locales/
```

**Результат для Grafana 12.0.0** (фрагмент):

```
cs-CZ
de-DE
en-US
es-ES
fr-FR
it-IT
ja-JP
ko-KR
nl-NL
pl-PL
pt-BR
pt-PT
ru-RU          ← есть!
sv-SE
tr-TR
zh-Hans
zh-Hant
```

**Вывод:** нужно обновить образ до **12.0+**, где русский перевод включён в сборку.

#### Шаг 4. Исправление конфигурации

В `docker-compose.yml` внесли два изменения:

```yaml
  grafana:
    image: grafana/grafana:12.0.0          # было: 11.2.0
    environment:
      GF_USERS_DEFAULT_LANGUAGE: ru-RU     # было: GF_DEFAULT_LOCALE (неверно)
```

#### Шаг 5. Применение и пересоздание контейнера

```powershell
cd f:\Projects\DevOps\PromGraf
docker compose up -d grafana
```

**Результат:**

```
Container promgraf-grafana  Recreate
Container promgraf-grafana  Recreated
Container promgraf-grafana  Started
```

#### Шаг 6. Проверка после исправления

```powershell
# переменная окружения
docker exec promgraf-grafana printenv GF_USERS_DEFAULT_LANGUAGE
# ru-RU

# файл локали в образе
docker exec promgraf-grafana ls /usr/share/grafana/public/locales/ | Select-String ru-RU
# ru-RU

# health check
curl.exe -s http://localhost:8347/api/health
```

**Результат health check:**

```json
{
  "database": "ok",
  "version": "12.0.0",
  "commit": "4c0e7045f97f356716755b47183b22e7f12bb4bf"
}
```

#### Шаг 7. Подтверждение пользователем

После `Ctrl+F5` интерфейс Grafana отображается на русском. Пункт «Русский» появился в профиле.

---

### Сводка проблем и решений

| # | Проблема | Симптом | Причина | Решение |
|---|----------|---------|---------|---------|
| 1 | Неверная env-переменная | Язык не меняется, `printenv GF_DEFAULT_LOCALE` показывает ru-RU, но UI на английском | `GF_DEFAULT_LOCALE` не соответствует ни одной настройке Grafana | Заменить на `GF_USERS_DEFAULT_LANGUAGE=ru-RU` |
| 2 | Старый образ Grafana | В профиле нет «Русский» в списке языков | В `grafana/grafana:11.2.0` отсутствует `/public/locales/ru-RU/` | Обновить образ до `grafana/grafana:12.0.0` |
| 3 | Кэш / старый профиль | После исправления всё ещё английский | Язык сохранён в настройках пользователя | `Ctrl+F5`, сменить язык в профиле или перелогиниться |

---

### Итоговая конфигурация `docker-compose.yml` (фрагмент Grafana)

```yaml
  grafana:
    image: grafana/grafana:12.0.0
    container_name: promgraf-grafana
    restart: unless-stopped
    ports:
      - "8347:3000"
    environment:
      GF_SECURITY_ADMIN_USER: admin
      GF_SECURITY_ADMIN_PASSWORD: admin
      GF_USERS_ALLOW_SIGN_UP: "false"
      GF_USERS_DEFAULT_LANGUAGE: ru-RU
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
    depends_on:
      - prometheus
```

**Справка по переменным:**

| Неверно (не работает) | Правильно | Секция в grafana.ini |
|-----------------------|-----------|----------------------|
| `GF_DEFAULT_LOCALE=ru-RU` | `GF_USERS_DEFAULT_LANGUAGE=ru-RU` | `[users]` → `default_language` |

---

### Пошаговая инструкция: русификация с нуля

```powershell
# 1. Убедиться, что в docker-compose.yml:
#    - image: grafana/grafana:12.0.0  (или новее)
#    - GF_USERS_DEFAULT_LANGUAGE: ru-RU

# 2. Применить
cd f:\Projects\DevOps\PromGraf
docker compose up -d grafana

# 3. Проверить переменную и наличие ru-RU
docker exec promgraf-grafana printenv GF_USERS_DEFAULT_LANGUAGE
docker exec promgraf-grafana ls /usr/share/grafana/public/locales/ | Select-String ru-RU

# 4. Проверить версию
curl.exe -s http://localhost:8347/api/health

# 5. Открыть UI и обновить кэш
start http://localhost:8347
# Ctrl+F5

# 6. При необходимости — вручную в профиле: Язык → Русский
```

---

### Все команды, выполненные при русификации

```powershell
# --- Первая попытка (неудачная) ---
# В docker-compose.yml добавили GF_DEFAULT_LOCALE: ru-RU
docker compose up -d grafana
docker exec promgraf-grafana printenv GF_DEFAULT_LOCALE
# ru-RU — переменная есть, но UI не меняется

# --- Диагностика ---
docker exec promgraf-grafana printenv | Select-String "GF_"
docker exec promgraf-grafana ls /usr/share/grafana/public/locales/
# В 11.2.0: de-DE, en-US, es-ES, fr-FR, pt-BR, zh-Hans — ru-RU отсутствует

docker run --rm --entrypoint ls grafana/grafana:11.2.0 /usr/share/grafana/public/locales/
docker run --rm --entrypoint ls grafana/grafana:12.0.0 /usr/share/grafana/public/locales/
# ru-RU есть только в 12.0.0

# --- Исправление ---
# docker-compose.yml: image 12.0.0 + GF_USERS_DEFAULT_LANGUAGE: ru-RU
docker compose up -d grafana

# --- Проверка после исправления ---
docker exec promgraf-grafana printenv GF_USERS_DEFAULT_LANGUAGE
docker exec promgraf-grafana ls /usr/share/grafana/public/locales/ | Select-String ru-RU
curl.exe -s http://localhost:8347/api/health
docker compose logs grafana --since 2m
```

---

### Что переводится, а что нет

| Компонент | Русский? | Примечание |
|-----------|----------|------------|
| Меню Grafana (Dashboards, Explore, Connections…) | Да | «Дашборды», «Обзор», «Подключения» и т.д. |
| Настройки, алерты, профиль | Да | Стандартная локализация Grafana |
| Импортированный Windows-дашборд | Нет | Названия панелей остаются на английском (из Grafana.com) |
| Prometheus UI | Нет | Официальной русской локали нет |
| Метрики / PromQL | Нет | Имена метрик всегда на английском (`windows_cpu_time_total` и т.п.) |

---

### Как увидеть русский интерфейс

1. Открыть http://localhost:8347
2. Обновить страницу с очисткой кэша: **`Ctrl+F5`**
3. Меню и кнопки должны отображаться на русском

### Если интерфейс остался на английском

**Вариант A — сменить в профиле:**

1. Иконка пользователя (правый верхний угол) → **Профиль**
2. **Язык** (или **Change language**)
3. Выбрать **Русский** → **Сохранить**

**Вариант B — перелогиниться:**

Выйти из Grafana и войти снова — подхватится `GF_USERS_DEFAULT_LANGUAGE`.

**Вариант C — «Русский» нет в списке:**

Значит в образе нет `ru-RU`. Проверить версию:

```powershell
curl.exe -s http://localhost:8347/api/health
docker exec promgraf-grafana ls /usr/share/grafana/public/locales/ | Select-String ru-RU
```

Нужен образ **12.0.0** или новее.

### Как вернуть английский

Изменить в `docker-compose.yml`:

```yaml
GF_USERS_DEFAULT_LANGUAGE: en-US
```

Применить:

```powershell
docker compose up -d grafana
```

### Другие языки (Grafana 12.0)

| Язык | Значение `GF_USERS_DEFAULT_LANGUAGE` |
|------|----------------------------------------|
| Русский | `ru-RU` |
| English | `en-US` |
| Deutsch | `de-DE` |
| Français | `fr-FR` |
| 中文 (简体) | `zh-Hans` |
| Português (Brasil) | `pt-BR` |
| Italiano | `it-IT` |
| 日本語 | `ja-JP` |
| Polski | `pl-PL` |
| Türkçe | `tr-TR` |

Полный список файлов локалей в текущем образе:

```powershell
docker exec promgraf-grafana ls /usr/share/grafana/public/locales/
```

### Перевод названий панелей дашборда

Grafana **не переводит** содержимое JSON-дашбордов автоматически. Чтобы русифицировать Windows-дашборд:

1. **Дашборды → Windows → Windows Exporter Dashboard**
2. **Редактировать**
3. Для каждой панели: **Заголовок панели** → переименовать на русский
4. **Сохранить дашборд**

Либо отредактировать `grafana/provisioning/dashboards/json/windows-exporter.json` (поле `"title"` у панелей) и перезапустить Grafana.

---

## Быстрая шпаргалка

```powershell
cd f:\Projects\DevOps\PromGraf

docker compose up -d          # запуск Prometheus + Grafana
docker compose down           # остановка
docker compose ps             # статус
docker compose logs -f        # логи

# windows_exporter
.\scripts\install-windows-exporter.ps1 -Mode Portable   # быстрый запуск
.\scripts\install-windows-exporter.ps1 -Mode Service    # сервис (admin)

# reload / проверка
curl.exe -X POST http://localhost:9189/-/reload
curl.exe -s -o NUL -w "exporter: %{http_code}\n" http://localhost:9182/metrics

# русификация Grafana — проверка
docker exec promgraf-grafana printenv GF_USERS_DEFAULT_LANGUAGE
docker exec promgraf-grafana ls /usr/share/grafana/public/locales/ | Select-String ru-RU
curl.exe -s http://localhost:8347/api/health

# URLs
# Grafana:           http://localhost:8347  (admin / admin, ru-RU, образ 12.0.0)
# Prometheus:        http://localhost:9189
# windows_exporter:  http://localhost:9182/metrics
# Dashboard:         Dashboards → Windows → Windows Exporter Dashboard
```

---

*Документ создан при первичном развёртывании стека PromGraf и дополняется по мере изменений.*

*История изменений:*
- *31 мая 2026 — первичное развёртывание Prometheus + Grafana*
- *31 мая 2026 — добавление метрик Windows (windows_exporter, dashboard, provisioning)*
- *31 мая 2026 — русификация Grafana: неудачная попытка (`GF_DEFAULT_LOCALE` + образ 11.2.0), диагностика, исправление (`GF_USERS_DEFAULT_LANGUAGE` + образ 12.0.0)*

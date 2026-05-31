# PromGraf

Готовый стек мониторинга на **Prometheus** и **Grafana** для Windows: Docker Compose, автоподключение datasource, дашборд Windows Exporter и русский интерфейс Grafana.

## Возможности

- Prometheus и Grafana в Docker с персистентными volumes
- Автоматический provisioning datasource Prometheus в Grafana
- Сбор метрик Windows-хоста через [windows_exporter](https://github.com/prometheus-community/windows_exporter)
- Готовый дашборд **Windows Exporter Dashboard** (Grafana.com ID 14694)
- Русский интерфейс Grafana по умолчанию (образ 12.0+)
- PowerShell-скрипт установки windows_exporter (сервис или portable)

## Архитектура

```
Windows Host
├── windows_exporter :9182/metrics
│
├── Docker (promgraf_default)
│   ├── Prometheus :9189  ──scrape──► host.docker.internal:9182
│   └── Grafana :8347     ──query───► prometheus:9090
│
└── Браузер
    ├── http://localhost:9189  — Prometheus UI
    └── http://localhost:8347  — Grafana
```

## Требования

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (Windows)
- PowerShell 5.1+ (для скрипта windows_exporter)
- Свободные порты на хосте: **9189**, **8347**, **9182** (или измените их в конфигурации)

> Порты выбраны нестандартными, чтобы не пересекаться с типичными dev-портами (3000, 5000–5002). При конфликте измените маппинг в `docker-compose.yml` и порт в скрипте установки exporter.

## Быстрый старт

```powershell
# Клонировать репозиторий и перейти в каталог проекта
git clone <repo-url> PromGraf
cd PromGraf

# Запустить стек
docker compose up -d

# Проверить статус
docker compose ps
curl.exe -s -o NUL -w "Prometheus: %{http_code}\n" http://localhost:9189/-/healthy
curl.exe -s http://localhost:8347/api/health
```

| Сервис | URL | Учётные данные |
|--------|-----|----------------|
| Grafana | http://localhost:8347 | `admin` / `admin` (смените после первого входа) |
| Prometheus | http://localhost:9189 | — |
| windows_exporter | http://localhost:9182/metrics | — |

## Метрики Windows

Prometheus в контейнере не видит ресурсы Windows-хоста напрямую. Нужен **windows_exporter** на хосте.

### Установка

```powershell
# Быстрый запуск без прав администратора (не переживает перезагрузку)
.\scripts\install-windows-exporter.ps1 -Mode Portable

# Постоянный Windows-сервис (PowerShell от администратора)
.\scripts\install-windows-exporter.ps1 -Mode Service
```

Скрипт скачивает бинарники в каталог `tools/` (не коммитится в git).

### Проверка

```powershell
curl.exe -s -o NUL -w "exporter: %{http_code}\n" http://localhost:9182/metrics
curl.exe -X POST http://localhost:9189/-/reload
```

В Prometheus: **Status → Targets** — job `windows` должен быть **UP**.

В Grafana: **Dashboards → Windows → Windows Exporter Dashboard**.

## Структура проекта

```
PromGraf/
├── docker-compose.yml
├── prometheus/
│   └── prometheus.yml
├── grafana/
│   └── provisioning/
│       ├── datasources/datasource.yml
│       └── dashboards/
│           ├── default.yml
│           └── json/windows-exporter.json
├── scripts/
│   └── install-windows-exporter.ps1
└── tools/                    # скачанные бинарники (в .gitignore)
```

## Конфигурация

### Prometheus — добавить target

Отредактируйте `prometheus/prometheus.yml`:

```yaml
  - job_name: my-app
    static_configs:
      - targets:
          - host.docker.internal:8080
```

Применить без перезапуска:

```powershell
curl.exe -X POST http://localhost:9189/-/reload
```

### Grafana — язык интерфейса

В `docker-compose.yml` задано `GF_USERS_DEFAULT_LANGUAGE: ru-RU`. Для английского:

```yaml
GF_USERS_DEFAULT_LANGUAGE: en-US
```

> Используйте `GF_USERS_DEFAULT_LANGUAGE`, не `GF_DEFAULT_LOCALE`. Русский доступен в образе **grafana/grafana:12.0.0** и новее.

### Учётные данные Grafana

Скопируйте `.env.example` в `.env` и задайте свои значения:

```powershell
copy .env.example .env
docker compose up -d
```

## Ежедневные команды

```powershell
docker compose up -d              # запуск
docker compose stop               # остановка
docker compose down               # удалить контейнеры (данные в volumes сохранятся)
docker compose down -v            # полная очистка включая данные
docker compose logs -f grafana    # логи
docker compose pull && docker compose up -d   # обновление образов
```

## Устранение неполадок

### Target `windows` = DOWN

1. Проверьте exporter: `curl.exe http://localhost:9182/metrics`
2. Запустите скрипт: `.\scripts\install-windows-exporter.ps1 -Mode Portable`
3. Reload Prometheus: `curl.exe -X POST http://localhost:9189/-/reload`

### Папка Windows в Grafana пустая

Частая причина — UTF-8 BOM в JSON дашборда. Пересохраните без BOM:

```powershell
$path = "grafana/provisioning/dashboards/json/windows-exporter.json"
$content = [System.IO.File]::ReadAllText($path)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($path, $content, $utf8NoBom)
docker compose restart grafana
```

### `curl` не работает в PowerShell

В PowerShell `curl` — alias для `Invoke-WebRequest`. Используйте `curl.exe` или `Invoke-WebRequest -UseBasicParsing`.

### Порт занят

Измените внешние порты в `docker-compose.yml`:

```yaml
ports:
  - "НОВЫЙ_ПОРТ:9090"   # prometheus
  - "НОВЫЙ_ПОРТ:3000"    # grafana
```

### Grafana на английском

1. Образ `grafana/grafana:12.0.0` или новее
2. Переменная `GF_USERS_DEFAULT_LANGUAGE: ru-RU`
3. Обновите страницу: `Ctrl+F5`

## Версии компонентов

| Компонент | Версия |
|-----------|--------|
| Prometheus | v2.53.0 |
| Grafana | 12.0.0 |
| windows_exporter | 0.31.6 (по умолчанию в скрипте) |

## Лицензия

[MIT](LICENSE)

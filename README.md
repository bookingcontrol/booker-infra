# booker-infra

Инфраструктура для системы бронирования столов.

## Содержимое

- `deploy/` - Helm charts, Kustomize манифесты, конфигурации для Prometheus, Grafana, Jaeger
- `docker-compose.yml` - Docker Compose для локальной разработки
- `migrations/` - SQL миграции (опционально, если оставляем централизованно)

## Локальный запуск

### Предварительные требования

1. Все репозитории должны быть в одной директории:
   ```
   booker/
   ├── booker-infra/          (этот репозиторий)
   ├── booker-admin-gateway/
   ├── booker-venue-svc/
   ├── booker-booking-svc/
   ├── booker-notify-svc/
   ├── booker-web/            (фронтенд)
   └── booker-contracts/
   ```

2. В каждом сервисе должен быть `go.sum`:
   ```bash
   cd ../booker-admin-gateway && go mod tidy && cd ../booker-infra
   cd ../booker-venue-svc && go mod tidy && cd ../booker-infra
   cd ../booker-booking-svc && go mod tidy && cd ../booker-infra
   cd ../booker-notify-svc && go mod tidy && cd ../booker-infra
   ```

### Быстрый старт

```bash
# Из директории booker-infra
make setup
```

Эта команда:
1. Соберёт фронтенд (`booker-web`)
2. Запустит всю инфраструктуру (PostgreSQL, Redis, Kafka, Prometheus, Grafana, Jaeger)
3. Соберёт и запустит все сервисы
4. Выполнит миграции
5. Заполнит тестовыми данными

### Пошаговый запуск

```bash
make up        # Запустить инфраструктуру и сервисы
make migrate   # Выполнить миграции
make seed      # Заполнить тестовыми данными
```

### Просмотр логов

```bash
make logs           # Логи всех сервисов
make logs-gateway   # Логи admin-gateway
make logs-venue     # Логи venue-svc
make logs-booking   # Логи booking-svc
make logs-notify    # Логи notify-svc
```

### Доступ к сервисам

- **Admin Gateway**: http://localhost:18080
- **Grafana**: http://localhost:3000 (admin/admin)
- **Jaeger**: http://localhost:16686
- **Prometheus**: http://localhost:9090
- **Kafka UI**: http://localhost:18083

## Развёртывание в Kubernetes

```bash
# Используя Helm
helm install booker ./deploy/helm/booker

# Или используя Kustomize
kubectl apply -k ./deploy/kustomize/overlays/production
```

## Структура

```
.
├── deploy/
│   ├── helm/          # Helm charts
│   ├── kustomize/     # Kustomize манифесты
│   ├── grafana/       # Grafana dashboards
│   ├── prometheus/    # Prometheus configs
│   └── jaeger/        # Jaeger configs
├── migrations/        # SQL миграции (опционально)
└── docker-compose.yml # Локальная разработка
```

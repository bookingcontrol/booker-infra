# booker-infra

Инфраструктура для системы бронирования столов.

## Содержимое

- `deploy/` - Helm charts, Kustomize манифесты, конфигурации для Prometheus, Grafana, Jaeger
- `docker-compose.yml` - Docker Compose для локальной разработки
- `migrations/` - SQL миграции (опционально, если оставляем централизованно)

## Локальный запуск

```bash
docker-compose up -d
```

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

# Infrastructure (infra)

## Обзор

Директория `infra` содержит всю инфраструктуру проекта Booker - систему управления бронированием столиков в ресторанах. Здесь находятся конфигурации для локальной разработки и развертывания, включая Docker Compose, миграции баз данных, настройки мониторинга и вспомогательные скрипты.

## 📁 Структура директории

```
infra/
├── cmd/
│   └── seed/               # Утилита для заполнения базы данных тестовыми данными
├── deploy/
│   ├── grafana/            # Конфигурация Grafana
│   │   ├── dashboards/     # Дашборды для визуализации метрик
│   │   └── datasources/    # Источники данных (Prometheus)
│   └── prometheus/         # Конфигурация Prometheus
│       └── prometheus.yml  # Настройки сбора метрик
├── migrations/             # SQL миграции для инициализации БД
├── docker-compose.yml      # Оркестрация всех сервисов и инфраструктуры
└── Makefile               # Команды для управления инфраструктурой
```

---

## 🏗️ Архитектура инфраструктуры

### Компоненты системы

Проект построен на микросервисной архитектуре со следующими компонентами:

#### **Бизнес-сервисы:**
- **admin-gateway** - API Gateway для админ-панели (HTTP REST API)
- **venue-svc** - Сервис управления площадками, залами и столами (gRPC)
- **booking-svc** - Сервис управления бронированиями (gRPC)
- **notify-svc** - Сервис отправки уведомлений (Kafka Consumer)
- **web** - Фронтенд приложение (React + Vite)

#### **Инфраструктурные компоненты:**

1. **Базы данных (PostgreSQL)**
   - `postgres-venue` - БД для venue-svc (порт 5432)
   - `postgres-booking` - БД для booking-svc (порт 5434)
   
2. **Кэш и распределенные блокировки (Redis)**
   - `redis-master` - Master нода (порт 7379)
   - `redis-replica1` - Replica 1
   - `redis-replica2` - Replica 2
   - `redis-sentinel1` - Sentinel для автоматического failover (опционально)

3. **Очередь сообщений (Kafka/Redpanda)**
   - `redpanda` - Kafka-совместимая платформа (порты 19092, 18081, 18082)
   - `kafka-ui` - Web UI для мониторинга Kafka (порт 18083)

4. **Мониторинг и наблюдаемость**
   - `prometheus` - Сбор метрик (порт 9090)
   - `grafana` - Визуализация метрик (порт 3000, admin/admin)
   - `jaeger` - Distributed tracing (порт 16686 для UI, 15268 для приема трейсов)

5. **Утилиты**
   - `migrate` - Выполнение SQL миграций
   - `seed` - Заполнение тестовыми данными

---

## 🔄 Межсервисное взаимодействие

### Коммуникация между сервисами

```
┌─────────────┐
│    Web      │
│  (Browser)  │
└──────┬──────┘
       │ HTTP REST
       ↓
┌─────────────────┐
│ admin-gateway   │ ← Redis (auth, rate limiting)
│   (HTTP API)    │
└────┬────────────┘
     │ gRPC         │ gRPC
     ↓              ↓
┌──────────┐  ┌──────────────┐
│venue-svc │  │ booking-svc  │
│ (gRPC)   │←─│   (gRPC)     │
└────┬─────┘  └──────┬───────┘
     │               │
     │ Kafka         │ Kafka (via Outbox)
     ↓               ↓
     └───────┬───────┘
         ┌───↓─────────┐
         │   Redpanda  │
         │   (Kafka)   │
         └───────┬─────┘
                 │
                 ↓
         ┌──────────────┐
         │  notify-svc  │
         │  (Consumer)  │
         └──────────────┘
```

### Протоколы взаимодействия

- **HTTP REST** - внешний API для клиентов (admin-gateway ↔ web)
- **gRPC** - синхронное межсервисное взаимодействие
- **Kafka** - асинхронная передача событий

---

## 🗄️ Работа с базами данных

### PostgreSQL конфигурация

#### Venue Database
```yaml
Host: postgres-venue
Port: 5432 (внешний 5432)
Database: venue
User: venue_user
Password: venue_pass
```

#### Booking Database
```yaml
Host: postgres-booking
Port: 5432 (внешний 5434)
Database: booking
User: booking_user
Password: booking_pass
```

### Миграции

Миграции находятся в директории `migrations/`:

1. **001_venue_schema.sql** - Схема для venue-svc
   - Таблицы: venues, rooms, tables, opening_hours, special_hours
   
2. **002_booking_schema.sql** - Схема для booking-svc
   - Таблицы: bookings, booking_events, outbox
   
3. **003_add_venue_phone_email.sql** - Добавление полей телефона и email

### Выполнение миграций

```bash
# Запуск миграций через Docker Compose
docker compose --profile tools run --rm migrate

# Или вручную через psql
PGPASSWORD=venue_pass psql -h localhost -U venue_user -d venue -f migrations/001_venue_schema.sql
```

---

## 🔴 Работа с Redis

### Архитектура Redis

Используется **Redis Master-Replica** конфигурация с опциональным Redis Sentinel для высокой доступности.

#### Конфигурация
```yaml
Master: redis-master:6379 (внешний 7379)
Replicas: redis-replica1, redis-replica2
Password: redis_pass
Sentinel: redis-sentinel1 (только в profile infra-full)
```

### Использование Redis в сервисах

1. **booking-svc** - Распределенные блокировки (holds) для предотвращения двойного бронирования
2. **venue-svc** - Кэширование layout'а столов
3. **admin-gateway** - Хранение сессий, rate limiting

### Пример использования (hold механизм)
```go
// Ключ: "hold:{venue_id}:{table_id}:{date}:{start_time}"
// Значение: booking_id
// TTL: 15 минут (HoldTTLMinutes)

holdKey := fmt.Sprintf("hold:%s:%s:%s:%s", venueID, tableID, date, startTime)
acquired, err := redis.SetNX(ctx, holdKey, bookingID, 15*time.Minute)
```

---

## 📨 Работа с Kafka (Redpanda)

### Архитектура событий

Проект использует **Redpanda** - Kafka-совместимую платформу для event streaming.

#### Конфигурация
```yaml
Brokers: redpanda:9092 (внешний localhost:19092)
Schema Registry: http://redpanda:8081 (внешний 18081)
Admin API: http://redpanda:8082 (внешний 18082)
UI: http://localhost:18083
```

### Topics

#### Booking Events
- `booking.held` - Бронирование создано и заблокировано
- `booking.confirmed` - Бронирование подтверждено
- `booking.cancelled` - Бронирование отменено
- `booking.expired` - Бронирование истекло
- `booking.seated` - Гости посажены за стол
- `booking.finished` - Бронирование завершено
- `booking.no_show` - Гости не пришли

#### Venue Events
- `table.layout.updated` - Изменен layout столов
- `venue.schedule.updated` - Изменено расписание работы

### Паттерн Outbox

**booking-svc** использует паттерн Outbox для гарантированной доставки событий:

1. События сохраняются в таблицу `outbox` в той же транзакции, что и изменение данных
2. Фоновый worker (каждые 5 секунд) читает pending события
3. События публикуются в Kafka
4. При успехе статус меняется на `sent`, при ошибке - retry или `dlq`

---

## 📊 Мониторинг

### Prometheus

**Конфигурация:** `deploy/prometheus/prometheus.yml`

Собирает метрики с:
- `admin-gateway:8080/metrics`
- `venue-svc:9091/metrics`
- `booking-svc:9092/metrics`
- `redpanda:9644/metrics`

**Интервал scraping:** 15 секунд

### Grafana

**URL:** http://localhost:3000  
**Credentials:** admin/admin

**Dashboards:**
- `deploy/grafana/dashboards/` - Преднастроенные дашборды

**Datasources:**
- Prometheus (автоматически настроен)

### Метрики

Каждый сервис экспортирует стандартные метрики Prometheus:
- HTTP/gRPC request count, duration, errors
- Database query count, duration
- Kafka publish count, errors
- Redis operation count, duration

---

## 🔍 Трейсинг

### Jaeger

**URL:** http://localhost:16686

Все сервисы отправляют трейсы в Jaeger для distributed tracing.

**Endpoint:** http://jaeger:14268/api/traces (внутри Docker)

Трейсы помогают отслеживать:
- Полный путь запроса через все сервисы
- Latency каждого шага
- Ошибки и их контекст

---

## 🚀 Запуск инфраструктуры

### Profiles

Docker Compose использует profiles для гибкого управления:

- `infra-min` - Минимальная инфраструктура (БД, Redis, Kafka, мониторинг)
- `infra-full` - Полная инфраструктура (+ Redis Sentinel)
- `apps` - Бизнес-сервисы
- `tools` - Утилиты (migrate, seed)
- `dev` - Режим разработки (web-dev с hot reload)
- `web` - Сборка фронтенда

### Команды запуска

```bash
# 1. Запуск только инфраструктуры
docker compose --profile infra-min up -d

# 2. Выполнение миграций
docker compose --profile tools run --rm migrate

# 3. Заполнение тестовыми данными
docker compose --profile tools run --rm seed

# 4. Запуск всех сервисов
docker compose --profile infra-min --profile apps up -d

# 5. Сборка фронтенда
docker compose --profile web run --rm web-build

# 6. Запуск фронтенда в dev-режиме
docker compose --profile dev up web-dev
```

### Makefile команды

```bash
make up          # Запустить все (infra + apps)
make down        # Остановить все
make logs        # Показать логи
make migrate     # Выполнить миграции
make seed        # Заполнить тестовыми данными
```

---

## 🧪 Тестирование

### Проверка работоспособности

```bash
# 1. Проверка инфраструктуры
docker compose ps

# 2. Проверка БД
psql -h localhost -p 5432 -U venue_user -d venue
psql -h localhost -p 5434 -U booking_user -d booking

# 3. Проверка Redis
redis-cli -h localhost -p 7379 -a redis_pass ping

# 4. Проверка Kafka
# Открыть http://localhost:18083

# 5. Проверка метрик
curl http://localhost:9091/metrics  # venue-svc
curl http://localhost:9092/metrics  # booking-svc

# 6. Проверка API
curl http://localhost:18080/health  # admin-gateway
```

---

## 🔧 Конфигурация

### Переменные окружения

Основные переменные настраиваются в `docker-compose.yml`:

#### Database
- `POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_DB`
- `POSTGRES_USER`, `POSTGRES_PASSWORD`

#### Redis
- `REDIS_ADDR` - адрес Redis (redis-master:6379)
- `REDIS_PASSWORD` - пароль

#### Kafka
- `KAFKA_BROKERS` - список брокеров (redpanda:9092)

#### Services
- `GRPC_VENUE_ADDR` - адрес venue-svc
- `GRPC_BOOKING_ADDR` - адрес booking-svc
- `JAEGER_ENDPOINT` - endpoint для трейсов
- `JWT_SECRET` - секрет для JWT токенов

### Порты

| Сервис         | Внутренний | Внешний | Описание                    |
|----------------|------------|---------|------------------------------|
| admin-gateway  | 8080       | 18080   | HTTP API                     |
| venue-svc      | 50051      | 50151   | gRPC                         |
| venue-svc      | 9091       | 9091    | Метрики                      |
| booking-svc    | 50052      | 50152   | gRPC                         |
| booking-svc    | 9092       | 9092    | Метрики                      |
| postgres-venue | 5432       | 5432    | PostgreSQL                   |
| postgres-booking| 5432      | 5434    | PostgreSQL                   |
| redis-master   | 6379       | 7379    | Redis                        |
| redpanda       | 9092       | 19092   | Kafka                        |
| redpanda       | 8081       | 18081   | Schema Registry              |
| kafka-ui       | 8080       | 18083   | Kafka UI                     |
| prometheus     | 9090       | 9090    | Метрики                      |
| grafana        | 3000       | 3000    | Дашборды                     |
| jaeger         | 16686      | 16686   | Jaeger UI                    |
| jaeger         | 14268      | 15268   | Trace collector              |
| web-dev        | 5173       | 5173    | Vite dev server              |

---

## 📝 Логирование

Все сервисы используют **zerolog** для структурированного логирования.

### Формат логов

**Development:**
```
2:34PM INF Venue service started port=50051
```

**Production:**
```json
{"level":"info","time":1234567890,"message":"Venue service started","port":50051}
```

### Просмотр логов

```bash
# Все сервисы
docker compose logs -f

# Конкретный сервис
docker compose logs -f venue-svc
docker compose logs -f booking-svc

# Последние N строк
docker compose logs --tail=100 venue-svc
```

---

## 🔒 Безопасность

### Продакшн рекомендации

1. **Пароли** - изменить все пароли из дефолтных
2. **JWT_SECRET** - использовать криптографически стойкий секрет
3. **Redis Sentinel** - включить для production (profile infra-full)
4. **SSL/TLS** - настроить для всех компонентов
5. **Сетевая изоляция** - использовать Docker networks
6. **Volume** - удалить dev-volume для web/dist в admin-gateway

---

## 🐛 Troubleshooting

### Общие проблемы

1. **Порты заняты (Windows)**
   - Порты 19586-19685 зарезервированы Windows
   - В проекте используются альтернативные порты

2. **Kafka не подключается**
   - Проверить: `docker compose logs redpanda`
   - Дождаться healthy status: `docker compose ps redpanda`

3. **Миграции не применяются**
   - Проверить healthcheck БД: `docker compose ps postgres-venue`
   - Выполнить вручную через psql

4. **Redis Sentinel проблемы на Windows**
   - Использовать profile `infra-min` вместо `infra-full`
   - DNS issues с Docker на Windows

---

## 📚 Дополнительные ресурсы

- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Redpanda Documentation](https://docs.redpanda.com/)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [Redis Documentation](https://redis.io/docs/)
- [Prometheus Documentation](https://prometheus.io/docs/)
- [Jaeger Documentation](https://www.jaegertracing.io/docs/)

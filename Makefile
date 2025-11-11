# Makefile для управления всей инфраструктурой и сервисами
# Предполагается, что все репозитории находятся в одной директории:
# booker/
# ├── booker-infra/      (этот репозиторий)
# ├── booker-admin-gateway/
# ├── booker-venue-svc/
# ├── booker-booking-svc/
# ├── booker-notify-svc/
# └── booker-contracts/

.PHONY: up down logs migrate seed build build-web rebuild rebuild-all setup status restart

# Start infrastructure and services
up:
	@echo "🚀 Starting infrastructure and services..."
	@docker-compose --profile infra-min --profile apps up -d
	@echo "⏳ Waiting for services to be ready..."
	@sleep 5
	@echo "✅ Services started!"
	@echo "📊 Admin Gateway: http://localhost:18080"
	@echo "📈 Grafana: http://localhost:3000 (admin/admin)"
	@echo "🔍 Jaeger: http://localhost:16686"
	@echo "📉 Prometheus: http://localhost:9090"
	@echo "📨 Kafka UI: http://localhost:18083"

# Start full infrastructure
up-full:
	@echo "🚀 Starting full infrastructure..."
	@docker-compose --profile infra-full --profile apps up -d
	@sleep 5
	@echo "✅ Services started!"

# Stop all services
down:
	@echo "🛑 Stopping all services..."
	@docker-compose --profile infra-min --profile apps --profile tools down -v
	@echo "✅ All services stopped"

# Run migrations (requires infrastructure to be running)
migrate:
	@echo "📦 Running migrations..."
	@docker-compose --profile infra-min run --rm migrate

# Seed sample data (requires infrastructure and migrations)
seed:
	@echo "🌱 Seeding sample data..."
	@docker-compose --profile infra-min run --rm seed

# Build web frontend (using Docker, works on all platforms)
build-web:
	@echo "🌐 Building web frontend..."
	@docker-compose --profile web run --rm web-build 2>/dev/null || echo "⚠️  Web build skipped (booker-web not found or already built)"

# Build all services
build:
	@echo "🔨 Building all services..."
	@docker-compose --profile apps build

# Rebuild and restart services
rebuild:
	@echo "🔄 Rebuilding and restarting services..."
	@docker-compose --profile infra-min --profile apps build --no-cache
	@docker-compose --profile infra-min --profile apps up -d

# Full rebuild: stop everything, remove images, rebuild from scratch, and restart
rebuild-all:
	@echo "🔄 Starting full rebuild of all services..."
	@echo ""
	@echo "Step 1: Stopping all services..."
	@docker-compose --profile infra-min --profile apps --profile tools down -v || true
	@echo ""
	@echo "Step 2: Building all images from scratch (no cache)..."
	@docker-compose --profile infra-min --profile apps build --no-cache --pull
	@echo ""
	@echo "Step 3: Starting all services..."
	@docker-compose --profile infra-min --profile apps up -d
	@echo ""
	@echo "Step 4: Waiting for services to be ready..."
	@sleep 15
	@echo ""
	@echo "Step 5: Running migrations..."
	@docker-compose --profile infra-min run --rm migrate || (echo "⚠️  Migration failed, retrying..." && sleep 5 && docker-compose --profile infra-min run --rm migrate)
	@echo ""
	@echo "Step 6: Seeding sample data..."
	@docker-compose --profile infra-min run --rm seed || echo "⚠️  Seed failed or already exists"
	@echo ""
	@echo "✅ Full rebuild complete!"
	@echo "📊 Admin Gateway: http://localhost:18080"
	@echo "📈 Grafana: http://localhost:3000 (admin/admin)"
	@echo "🔍 Jaeger: http://localhost:16686"
	@echo "📉 Prometheus: http://localhost:9090"
	@echo "📨 Kafka UI: http://localhost:18083"

# Full setup: start infrastructure, run migrations, seed data
setup:
	@echo "🚀 Starting full setup..."
	@echo "Step 1: Building web frontend..."
	@docker-compose --profile web run --rm web-build 2>/dev/null || echo "⚠️  Web build skipped (booker-web not found or already built)"
	@echo "Step 2: Pulling Docker images (if needed)..."
	@docker-compose --profile infra-min --profile apps pull || echo "⚠️  Some images failed to pull, continuing anyway..."
	@echo "Step 3: Starting infrastructure and services..."
	@docker-compose --profile infra-min --profile apps up -d || (echo "❌ Failed to start services." && exit 1)
	@echo "Step 4: Waiting for databases to be ready..."
	@sleep 15
	@echo "Step 5: Running migrations..."
	@docker-compose --profile infra-min run --rm migrate || (echo "Migration failed, retrying..." && sleep 5 && docker-compose --profile infra-min run --rm migrate)
	@echo "Step 6: Seeding sample data..."
	@docker-compose --profile infra-min run --rm seed || echo "⚠️  Seed skipped"
	@echo ""
	@echo "✅ Setup complete!"
	@echo "📊 Admin Gateway: http://localhost:18080"
	@echo "📈 Grafana: http://localhost:3000 (admin/admin)"
	@echo "🔍 Jaeger: http://localhost:16686"
	@echo "📉 Prometheus: http://localhost:9090"
	@echo "📨 Kafka UI: http://localhost:18083"

# Show service status
status:
	@docker-compose ps

# View logs
logs:
	@docker-compose --profile infra-min --profile apps logs -f admin-gateway venue-svc booking-svc

logs-all:
	@docker-compose --profile infra-min --profile apps logs -f

logs-gateway:
	@docker-compose --profile infra-min --profile apps logs -f admin-gateway

logs-venue:
	@docker-compose --profile infra-min --profile apps logs -f venue-svc

logs-booking:
	@docker-compose --profile infra-min --profile apps logs -f booking-svc

logs-notify:
	@docker-compose --profile infra-min --profile apps logs -f notify-svc

# Restart all application services
restart:
	@echo "🔄 Restarting all application services..."
	@docker-compose --profile infra-min --profile apps restart

# Restart a specific service
restart-service:
	@if [ -z "$(SERVICE)" ]; then \
		echo "❌ Please specify SERVICE variable. Example: make restart-service SERVICE=admin-gateway"; \
		exit 1; \
	fi
	@echo "🔄 Restarting $(SERVICE)..."
	@docker-compose --profile infra-min --profile apps restart $(SERVICE)

# Rebuild and restart a specific service
rebuild-service:
	@if [ -z "$(SERVICE)" ]; then \
		echo "❌ Please specify SERVICE variable. Example: make rebuild-service SERVICE=admin-gateway"; \
		exit 1; \
	fi
	@echo "🔨 Rebuilding and restarting $(SERVICE)..."
	@docker-compose --profile infra-min --profile apps build $(SERVICE)
	@docker-compose --profile infra-min --profile apps up -d $(SERVICE)


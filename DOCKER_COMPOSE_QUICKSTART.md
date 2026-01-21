# Consearch App - Docker Compose Quick Start

## Prerequisites
- Docker Engine 20.10+
- Docker Compose 2.0+
- Git

## Quick Start

### 1. Clone Repository
```bash
cd e:/consearch-app
```

### 2. Environment Setup
Buat file `.env`:
```bash
# Database
DB_USER=consearch
DB_PASSWORD=password123
DB_NAME=consearch_db

# Node
NODE_ENV=production
JWT_SECRET=rahsia-kunci-jwt-anda-yang-aman

# Grafana
GRAFANA_ADMIN_PASSWORD=admin123
```

### 3. Build & Start Services
```bash
# Build images
docker-compose build

# Start all services (detached mode)
docker-compose up -d

# View logs
docker-compose logs -f

# Or specific service
docker-compose logs -f backend
```

### 4. Access Applications

| Service | URL | Credentials |
|---------|-----|-------------|
| Frontend | http://localhost | - |
| Backend API | http://localhost:3000 | - |
| Prometheus | http://localhost:9090 | - |
| Grafana | http://localhost:3001 | admin / admin123 |
| AlertManager | http://localhost:9093 | - |

### 5. Testing API
```bash
# Health check
curl http://localhost:3000/health

# Get metrics
curl http://localhost:3000/metrics

# Book ticket (example)
curl -X POST http://localhost:3000/api/book/1 \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_TOKEN"
```

### 6. Database Operations
```bash
# Access PostgreSQL
docker exec -it consearch-postgres psql -U consearch -d consearch_db

# Run migrations
docker-compose exec backend npm run migrate

# View logs
docker-compose logs postgres
```

### 7. Monitoring

#### Prometheus Query Examples
```
# Request rate
rate(http_requests_total[5m])

# Error rate
rate(http_requests_total{status=~"5.."}[5m])

# Database query latency (p95)
histogram_quantile(0.95, rate(db_query_duration_seconds_bucket[5m]))

# Tickets sold
increase(tickets_sold_total[1h])
```

#### Grafana Dashboard Setup
1. Login: http://localhost:3001 (admin/admin123)
2. Add Data Source:
   - Type: Prometheus
   - URL: http://prometheus:9090
3. Import Dashboard atau buat custom

### 8. Load Testing
```bash
# Install k6
choco install k6  # Windows

# Run load test
k6 run loadtest.js
```

## Troubleshooting

### Backend tidak connect ke Database
```bash
# Check network
docker network ls
docker network inspect consearch-app_consearch-network

# Check logs
docker-compose logs backend
docker-compose logs postgres

# Verify database
docker exec consearch-postgres psql -U consearch -d consearch_db -c "SELECT 1;"
```

### Port sudah terpakai
```bash
# Find process using port
netstat -ano | findstr :3000  # Windows

# Atau ubah port di docker-compose.yml
ports:
  - "3001:3000"
```

### Memory/CPU issues
```bash
# Check stats
docker stats

# Limit resources di docker-compose.yml
services:
  backend:
    deploy:
      resources:
        limits:
          cpus: '1'
          memory: 512M
```

### Reset everything
```bash
# Stop all services
docker-compose down

# Remove volumes (including data)
docker-compose down -v

# Remove images
docker-compose down --rmi all

# Start fresh
docker-compose up -d
```

## Development Workflow

### Code Changes
```bash
# 1. Edit file
# 2. Rebuild image
docker-compose build backend

# 3. Restart service
docker-compose up -d backend

# 4. Check logs
docker-compose logs -f backend
```

### Database Schema Changes
```bash
# Edit init.sql atau create migration

# Option 1: Clean restart
docker-compose down -v
docker-compose up -d

# Option 2: Manual migration
docker-compose exec backend npm run migrate
```

### Frontend Changes
```bash
# Edit file di public/

# No need to rebuild (nginx mounts directory)
# Just refresh browser
```

## Production Considerations

⚠️ For production deployment:
1. Use strong JWT_SECRET and passwords
2. Enable HTTPS/SSL in Nginx
3. Setup external database (managed PostgreSQL)
4. Use secrets management (Vault, AWS Secrets Manager)
5. Configure backup strategy
6. Setup log aggregation (ELK, Loki)
7. Enable rate limiting & CORS properly
8. Use CDN for static assets
9. Enable database replication
10. Setup automated monitoring & alerting

Lihat [CLOUD_NATIVE_ARCHITECTURE.md](CLOUD_NATIVE_ARCHITECTURE.md) untuk Kubernetes deployment.

## Useful Commands

```bash
# View all services status
docker-compose ps

# View specific logs
docker-compose logs -f backend --tail 100

# Execute command in container
docker-compose exec backend node -v
docker-compose exec postgres psql -U consearch -d consearch_db

# Restart service
docker-compose restart backend

# Pause services
docker-compose pause

# Resume services
docker-compose unpause

# View docker-compose config
docker-compose config

# Validate docker-compose file
docker-compose config --quiet
```

## Security Notes

✅ Current setup includes:
- Non-root containers
- Network segmentation
- Health checks
- Resource limits
- Secret management

⚠️ Additional recommendations:
- Enable Kubernetes Network Policies
- Use Pod Security Policies
- Implement RBAC
- Setup audit logging
- Use admission controllers
- Scan images for vulnerabilities
- Keep base images updated

---

For more details, see [CLOUD_NATIVE_ARCHITECTURE.md](CLOUD_NATIVE_ARCHITECTURE.md)

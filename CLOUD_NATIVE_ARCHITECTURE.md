# Cloud Native Architecture - Consearch App

## 📋 Gambaran Umum Arsitektur

Aplikasi Consearch dibangun menggunakan prinsip **Cloud Native** dengan komponen-komponen yang dapat diskalakan, resilient, dan observable.

```
┌─────────────────────────────────────────────────────────────┐
│                    Internet / Users                         │
└────────────────┬────────────────────────────────────────────┘
                 │
         ┌───────▼────────┐
         │   Nginx        │
         │  (Reverse      │
         │   Proxy)       │
         └───────┬────────┘
                 │
    ┌────────────┴──────────┐
    │                       │
┌───▼────┐          ┌──────▼──────┐
│Frontend│          │  Backend    │
│(Static)│          │ API (Node)  │
│  HTML  │          │             │
│  CSS   │          │ - Auth      │
│  JS    │          │ - Booking   │
│ Nginx  │          │ - Metrics   │
└────────┘          └──────┬──────┘
                           │
                    ┌──────▼──────┐
                    │  PostgreSQL │
                    │  Database   │
                    └─────────────┘

Monitoring Layer:
┌────────────────┬────────────────┬──────────────────┐
│  Prometheus    │    Grafana     │  AlertManager    │
│  (Metrics)     │  (Dashboard)   │   (Alerting)     │
└────────────────┴────────────────┴──────────────────┘
```

---

## 🏗️ Komponen Sistem

### 1. **Reverse Proxy - Nginx**
- **File**: `nginx/nginx.conf`
- **Port**: 80 (HTTP), 443 (HTTPS - opsional)
- **Fungsi**:
  - Load balancing request ke backend
  - Serving static files frontend
  - SSL/TLS termination
  - Rate limiting & security headers
  - Gzip compression

**Fitur Utama**:
- Rate limiting (100 req/s untuk API, 5 req/m untuk login)
- Health check endpoint
- Upstream connection pooling
- Request/Response buffering

---

### 2. **Frontend - Static Website**
- **Technology**: HTML, CSS, JavaScript (Vanilla)
- **Dockerfile**: `Dockerfile.frontend`
- **Base Image**: `nginx:alpine` (lightweight)
- **Files**:
  - `public/index.html` - Halaman utama
  - `public/login.html` - Halaman login
  - `public/register.html` - Halaman register
  - `public/images/` - Asset gambar

**Deployment**:
- Containerized dengan Nginx
- Multi-stage build untuk optimasi
- Health checks via `/health` endpoint
- ReadOnly filesystem untuk security

---

### 3. **Backend API - Node.js/Express**
- **Dockerfile**: `Dockerfile.backend`
- **Port**: 3000
- **Base Image**: `node:18-alpine`

**Features**:
- Express.js REST API
- PostgreSQL connection pooling
- JWT authentication
- Passport.js integrations (Google OAuth)
- Prometheus metrics collection
- Session management

**Environment Variables** (dari `.env`):
```
NODE_ENV=production
DB_HOST=postgres
DB_USER=consearch
DB_PASSWORD=password123
DB_NAME=consearch_db
JWT_SECRET=rahsia-kunci-jwt-anda
```

**Health Endpoints**:
- `GET /health` - Liveness probe
- `GET /metrics` - Prometheus metrics

---

### 4. **Database - PostgreSQL**
- **Image**: `postgres:15-alpine`
- **Port**: 5432
- **Storage**: PersistentVolume (untuk Kubernetes) / Named volume (Docker Compose)

**Features**:
- Connection pooling
- Automated backups (via scripts)
- Health checks
- Initialization script (`init.sql`)

---

### 5. **Monitoring & Observability Stack**

#### **Prometheus**
- **Image**: `prom/prometheus:latest`
- **Port**: 9090
- **Config**: `prometheus.yml`
- **Metrics Collected**:
  - HTTP request duration
  - Database query latency
  - Tickets sold counter
  - CPU/Memory usage
  - Error rates

#### **Grafana**
- **Image**: `grafana/grafana:latest`
- **Port**: 3001 (compose) / 3000 (k8s)
- **Features**:
  - Dashboard visualisasi
  - Real-time alerts
  - Multi-datasource support

#### **AlertManager**
- **Image**: `prom/alertmanager:latest`
- **Port**: 9093
- **Fungsi**: Alert routing & notification

---

## 🐳 Docker Compose Deployment (Development/Testing)

### File: `docker-compose.yml`

**Services**:
1. **postgres** - Database
2. **backend** - API server
3. **frontend** - Web server (Nginx)
4. **prometheus** - Metrics collector
5. **grafana** - Dashboard
6. **alertmanager** - Alert management

### Cara Jalankan:

```bash
# Clone/Navigate ke project
cd e:/consearch-app

# Build images
docker-compose build

# Start all services
docker-compose up -d

# View logs
docker-compose logs -f backend

# Stop services
docker-compose down

# Cleanup volumes
docker-compose down -v
```

### Access Points (Compose):
- **Frontend**: http://localhost
- **Backend API**: http://localhost:3000
- **Prometheus**: http://localhost:9090
- **Grafana**: http://localhost:3001 (admin/admin)
- **AlertManager**: http://localhost:9093

---

## ☸️ Kubernetes Deployment (Production)

### Files:
- `k8s/deployment.yaml` - Core services (postgres, backend, frontend)
- `k8s/monitoring.yaml` - Prometheus, Grafana, AlertManager

### Architecture Features:

#### **StatefulSet - PostgreSQL**
```yaml
- Replicas: 1 (single instance)
- Storage: 10Gi PersistentVolume
- Health checks: liveness & readiness probes
```

#### **Deployment - Backend**
```yaml
- Replicas: 3 (minimum)
- Strategy: RollingUpdate (0 downtime)
- Auto-scaling: 3-10 pods based on CPU/Memory
- Pod Anti-Affinity: Spread across nodes
- Resource Requests/Limits: 256Mi/512Mi memory
- Security: Non-root user, read-only filesystem
```

#### **Deployment - Frontend**
```yaml
- Replicas: 2
- Strategy: RollingUpdate
- Resources: 128Mi/256Mi memory
```

#### **Network Policies**
- Backend hanya accept traffic dari Frontend
- Backend hanya bisa connect ke PostgreSQL
- DNS allowed untuk eksternal services

#### **Horizontal Pod Autoscaler (HPA)**
- Min replicas: 3
- Max replicas: 10
- Trigger: CPU > 70% atau Memory > 80%

### Deploy ke Kubernetes:

```bash
# Create namespace
kubectl create namespace consearch

# Apply configurations
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/monitoring.yaml

# Verify deployment
kubectl get pods -n consearch
kubectl get svc -n consearch

# Port forward untuk testing
kubectl port-forward svc/frontend 80:80 -n consearch
kubectl port-forward svc/grafana 3000:3000 -n consearch
```

---

## 📊 Monitoring & Observability

### Metrics Collected:

**Backend (app.js)**:
```javascript
- http_request_duration_seconds (histogram)
- db_query_duration_seconds (histogram)
- tickets_sold_total (counter)
- Standard metrics (CPU, memory, GC)
```

### Grafana Dashboards:

1. **System Health**
   - CPU, Memory, Disk usage
   - Network I/O

2. **Application Performance**
   - Request rate, latency, errors
   - Database query performance
   - Business metrics (tickets sold)

3. **Database**
   - Connection pool status
   - Query duration
   - Cache hit ratio

### Alerting Rules (AlertManager):

```
- Backend down (no heartbeat > 1 min)
- High error rate (> 5%)
- Database latency (> 1s)
- Memory usage (> 80%)
- CPU usage (> 80%)
```

---

## 🔐 Security Best Practices

### Network Security
- ✅ Non-root containers (UID 1001/101)
- ✅ Read-only root filesystem
- ✅ No privileged capabilities
- ✅ Network policies for pod-to-pod communication
- ✅ Secret management (ConfigMap + Secrets)

### HTTP Security Headers (Nginx)
```
- X-Frame-Options: SAMEORIGIN
- X-Content-Type-Options: nosniff
- X-XSS-Protection: 1; mode=block
- Referrer-Policy: strict-origin
- Permissions-Policy: geolocation, microphone, camera disabled
```

### Rate Limiting
- API: 100 req/s per IP
- Login: 5 req/minute per IP

---

## 📈 Scaling Strategy

### Horizontal Scaling (HPA)
```
Backend: 3-10 pods
Frontend: 2+ pods
Database: Replicated setup (future)
```

### Vertical Scaling
Resource limits dapat disesuaikan per pod.

### Load Distribution
- **Nginx**: Least connection algorithm
- **Kubernetes**: Service load balancing
- **Database**: Connection pooling

---

## 🚀 CI/CD Integration

### Build & Push Images:

```bash
# Build backend
docker build -f Dockerfile.backend -t consearch-backend:latest .

# Build frontend
docker build -f Dockerfile.frontend -t consearch-frontend:latest .

# Push to registry
docker push your-registry/consearch-backend:latest
docker push your-registry/consearch-frontend:latest
```

### Deployment Pipeline:
1. Build Docker images
2. Push ke container registry
3. Update Kubernetes manifests
4. Apply via GitOps tool (ArgoCD, Flux)

---

## 📝 Environment Configuration

### .env file (Development)
```
NODE_ENV=production
DB_HOST=postgres
DB_USER=consearch
DB_PASSWORD=password123
DB_NAME=consearch_db
DB_PORT=5432
JWT_SECRET=rahsia-kunci-jwt-anda
GRAFANA_ADMIN_PASSWORD=admin
```

### ConfigMap (Kubernetes)
Defined di `k8s/deployment.yaml` untuk non-sensitive data.

### Secrets (Kubernetes)
Defined di `k8s/deployment.yaml` untuk sensitive data (passwords, keys).

---

## 🔧 Troubleshooting

### Backend tidak connect ke database
```bash
# Check database service
kubectl get svc -n consearch

# Check logs
kubectl logs -f deployment/backend -n consearch

# Verify DNS
kubectl exec -it deployment/backend -n consearch -- nslookup postgres
```

### High memory usage
```bash
# Check pod metrics
kubectl top pods -n consearch

# Increase limits di deployment.yaml
resources:
  limits:
    memory: "1Gi"
```

### Prometheus scrape failing
```bash
# Check endpoint
kubectl port-forward svc/backend 3000:3000 -n consearch
curl http://localhost:3000/metrics
```

---

## 📚 Resource References

- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Prometheus](https://prometheus.io/)
- [Grafana](https://grafana.com/)
- [Nginx](https://nginx.org/)
- [Docker Best Practices](https://docs.docker.com/develop/dev-best-practices/)
- [12-Factor App](https://12factor.net/)

---

## ✅ Checklist Pre-Production

- [ ] Environment variables properly configured
- [ ] Database backups automated
- [ ] SSL/TLS certificates setup (Ingress)
- [ ] Monitoring alerts configured
- [ ] Log aggregation setup (ELK/Loki)
- [ ] RBAC policies defined
- [ ] Network policies enforced
- [ ] Resource quotas set per namespace
- [ ] Pod disruption budgets configured
- [ ] Disaster recovery plan documented

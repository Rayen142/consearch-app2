# Monitoring & Observability Guide

## 📊 Overview

Aplikasi Consearch Anda dilengkapi dengan stack monitoring lengkap:
- **Prometheus**: Mengumpulkan metrics
- **Grafana**: Visualisasi data
- **AlertManager**: Alert management

---

## 🔍 Metrics yang Dikumpulkan

### HTTP Request Metrics (dari Nginx & Backend)

```
http_request_duration_seconds (Histogram)
- Labels: method, route, status
- Buckets: 0.1s, 0.5s, 1s, 2s, 5s
- Gunakan: Analisis latency, SLA monitoring
- Query: 
  rate(http_request_duration_seconds_sum[5m]) / rate(http_request_duration_seconds_count[5m])
```

### Database Metrics

```
db_query_duration_seconds (Histogram)
- Labels: query_type
- Buckets: 1ms, 10ms, 100ms, 500ms, 1s
- Gunakan: Monitor database performance
- Query:
  histogram_quantile(0.95, rate(db_query_duration_seconds_bucket[5m]))
```

### Business Metrics

```
tickets_sold_total (Counter)
- Gunakan: Track ticket sales
- Query:
  rate(tickets_sold_total[1h])
```

### System Metrics (dari Node Exporter)

```
- node_cpu_seconds_total: CPU usage
- node_memory_MemAvailable_bytes: Available memory
- node_disk_io_time_seconds_total: Disk I/O time
- node_network_receive_bytes_total: Network receive
- node_network_transmit_bytes_total: Network transmit
```

---

## 🎯 Key Monitoring Queries

### 1. Request Rate (requests per second)
```promql
rate(http_requests_total[5m])
```

### 2. Error Rate
```promql
rate(http_requests_total{status=~"5.."}[5m])
```

### 3. P95 Latency
```promql
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))
```

### 4. P99 Latency
```promql
histogram_quantile(0.99, rate(http_request_duration_seconds_bucket[5m]))
```

### 5. Database Query Latency (P95)
```promql
histogram_quantile(0.95, rate(db_query_duration_seconds_bucket[5m]))
```

### 6. Tickets Sold per Hour
```promql
increase(tickets_sold_total[1h])
```

### 7. CPU Usage %
```promql
100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```

### 8. Memory Usage %
```promql
(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100
```

### 9. Pod Restarts
```promql
rate(container_last_seen{pod!=""}[5m]) > 0
```

### 10. Available Memory MB
```promql
node_memory_MemAvailable_bytes / 1024 / 1024
```

---

## 📊 Recommended Dashboards

### Dashboard 1: Overview (Main Dashboard)
**Panels**:
1. Request Rate (gauge)
   - Query: `rate(http_requests_total[5m])`
   
2. Error Rate % (gauge)
   - Query: `rate(http_requests_total{status=~"5.."}[5m]) / rate(http_requests_total[5m]) * 100`
   
3. P95 Latency (gauge)
   - Query: `histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))`
   
4. Tickets Sold (counter)
   - Query: `increase(tickets_sold_total[24h])`

### Dashboard 2: Performance
**Panels**:
1. Response Time Distribution (heatmap)
   - Query: `http_request_duration_seconds_bucket`
   
2. Database Query Latency (line)
   - Query: `histogram_quantile(0.95, rate(db_query_duration_seconds_bucket[5m]))`
   
3. Requests by Status (pie)
   - Query: `rate(http_requests_total[5m])`
   
4. Requests by Endpoint (bar)
   - Query: `rate(http_requests_total[5m]) by (route)`

### Dashboard 3: Infrastructure
**Panels**:
1. CPU Usage (line)
   - Query: `100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)`
   
2. Memory Usage (line)
   - Query: `(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100`
   
3. Disk Usage (gauge)
   - Query: `(node_filesystem_size_bytes - node_filesystem_free_bytes) / node_filesystem_size_bytes * 100`
   
4. Network I/O (line)
   - Query: `rate(node_network_receive_bytes_total[5m])` + `rate(node_network_transmit_bytes_total[5m])`

### Dashboard 4: Business Metrics
**Panels**:
1. Tickets Sold per Hour (bar)
   - Query: `increase(tickets_sold_total[1h])`
   
2. Average Order Value (line)
   - Query: `rate(total_revenue[1h]) / rate(orders_total[1h])`
   
3. User Conversion Rate (gauge)
   - Query: `rate(checkout_success_total[1h]) / rate(checkout_initiated_total[1h]) * 100`

---

## 🚨 Alert Rules

### Critical Alerts

#### 1. Backend Down
```yaml
alert: BackendDown
expr: up{job="backend"} == 0
for: 1m
severity: critical
```

#### 2. High Error Rate
```yaml
alert: HighErrorRate
expr: rate(http_requests_total{status=~"5.."}[5m]) / rate(http_requests_total[5m]) > 0.05
for: 5m
severity: warning
```

#### 3. High Latency
```yaml
alert: HighLatency
expr: histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m])) > 1
for: 5m
severity: warning
```

#### 4. Database Latency
```yaml
alert: HighDatabaseLatency
expr: histogram_quantile(0.95, rate(db_query_duration_seconds_bucket[5m])) > 0.5
for: 5m
severity: warning
```

#### 5. Memory Usage High
```yaml
alert: HighMemoryUsage
expr: (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) > 0.85
for: 5m
severity: warning
```

#### 6. CPU Usage High
```yaml
alert: HighCPUUsage
expr: rate(node_cpu_seconds_total{mode!="idle"}[5m]) > 0.8
for: 5m
severity: warning
```

#### 7. Disk Usage Critical
```yaml
alert: DiskUsageCritical
expr: (node_filesystem_size_bytes - node_filesystem_free_bytes) / node_filesystem_size_bytes > 0.9
for: 5m
severity: critical
```

#### 8. Pod Crash Loop
```yaml
alert: PodCrashLoop
expr: rate(container_last_seen{pod!=""}[5m]) > 0
for: 5m
severity: warning
```

---

## 📈 Creating Dashboards in Grafana

### Step 1: Login
```
URL: http://localhost:3001
Username: admin
Password: admin123
```

### Step 2: Create New Dashboard
1. Click "+" → Dashboard
2. Click "Add new panel"
3. Select "Prometheus" as data source

### Step 3: Add Queries
1. Select metric from dropdown or type query
2. Choose visualization type (Graph, Gauge, Pie, Table, etc.)
3. Configure axes, legend, colors
4. Click "Save"

### Example: Request Rate Gauge
```
Query: rate(http_requests_total[5m])
Visualization: Gauge
Min: 0
Max: 1000
Thresholds: 0, 500, 1000
Colors: Green, Yellow, Red
```

### Example: Latency Line Chart
```
Query: histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))
Visualization: Graph
Y-axis label: Duration (seconds)
Thresholds: Add line at 1.0 (SLA)
```

---

## 🔔 Setting Up Alerts (Slack)

### Step 1: Get Slack Webhook URL
1. Create Slack app: https://api.slack.com/apps
2. Enable "Incoming Webhooks"
3. Create new webhook → Copy URL

### Step 2: Update alertmanager.yml
```yaml
global:
  slack_api_url: 'YOUR_SLACK_WEBHOOK_URL'

route:
  receiver: 'slack'

receivers:
  - name: 'slack'
    slack_configs:
      - channel: '#alerts'
        title: 'Alert: {{ .GroupLabels.alertname }}'
        text: '{{ .CommonAnnotations.description }}'
```

### Step 3: Reload AlertManager
```bash
docker-compose exec alertmanager kill -HUP 1
```

### Step 4: Test Alert
```bash
# Trigger test alert by stopping backend
docker-compose stop backend

# Notification akan masuk ke Slack
```

---

## 📱 Grafana Notifications

### Via Email
1. Go to Grafana Settings → Notifications
2. Add Notification Channel
3. Select "Email" type
4. Enter email address
5. Test and save

### Via Webhook
1. Add Notification Channel
2. Select "Webhook" type
3. Enter webhook URL
4. Test and save

### Setup Alert Rule
1. Create dashboard panel
2. Click "Alert" tab
3. Set condition & thresholds
4. Choose notification channel
5. Save

---

## 🎓 Monitoring Best Practices

### 1. Define SLOs
```
- Availability: 99.9%
- Latency P95: < 1 second
- Error Rate: < 0.1%
```

### 2. Alert on Business Metrics
```
- Ticket sales down by 50%
- Checkout failures > 5%
- User session duration < 2 min
```

### 3. Regular Alerts Review
- Weekly check: False positive rate
- Monthly review: Alert thresholds
- Quarterly: SLO achievement

### 4. Dashboard Updates
- Keep main dashboard focused (max 6 panels)
- Create detailed dashboards by team
- Share dashboards with stakeholders

### 5. Metrics Retention
```
Prometheus default: 15 days
Production recommendation: 30-90 days
```

---

## 🔧 Troubleshooting Monitoring

### Issue: Prometheus not scraping backend
```
Solution: 
1. Check backend /metrics endpoint
2. Verify network connectivity
3. Review Prometheus config
4. Check logs: docker-compose logs prometheus
```

### Issue: Grafana not showing data
```
Solution:
1. Verify Prometheus data source configured
2. Check if metrics exist: http://localhost:9090
3. Verify time range selection
4. Reload dashboard
```

### Issue: Alerts not firing
```
Solution:
1. Check alert rule in Prometheus
2. Verify notification channel configured
3. Test with manual alert trigger
4. Check AlertManager logs
```

### Issue: Missing metrics
```
Solution:
1. Verify metrics are being collected
2. Check app.js for prometheus client setup
3. Ensure backend is scrape-able
4. Look for errors in Prometheus UI
```

---

## 📊 Metrics Export (for external systems)

### Export to CSV (from Prometheus)
```
1. Go to http://localhost:9090/graph
2. Enter query
3. Click "Table" view
4. Copy values
```

### Remote Storage (Production)
```yaml
# Add to prometheus.yml
remote_write:
  - url: "https://your-remote-storage/write"
    basic_auth:
      username: 'your-username'
      password: 'your-password'
```

---

## 🎯 SLA Tracking

### Calculate SLA%
```promql
(
  count(up{job="backend"} == 1)
  /
  count(up{job="backend"})
) * 100
```

### Calculate Error Budget
```
Monthly allowance: (1 - SLO%) * days * 24 * 60
Example (99.9% SLO, 30 days):
(1 - 0.999) * 30 * 24 * 60 = 43.2 minutes
```

---

## 📚 Documentation Links

- [Prometheus Query Language](https://prometheus.io/docs/prometheus/latest/querying/basics/)
- [Grafana Dashboards](https://grafana.com/docs/grafana/latest/dashboards/)
- [Alert Rules](https://prometheus.io/docs/prometheus/latest/configuration/alerting_rules/)
- [Node Exporter Metrics](https://github.com/prometheus/node_exporter)

---

Gunakan guides ini untuk setup monitoring yang comprehensive! 🚀

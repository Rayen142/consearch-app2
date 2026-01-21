# Kubernetes Deployment Guide - Consearch App

## Prerequisites

- Kubernetes cluster (v1.20+)
  - Minikube, Kind, EKS, GKE, AKS, DigitalOcean, etc.
- `kubectl` CLI installed
- Container images pushed to registry (ECR, Docker Hub, GCR, etc.)

## Architecture Overview

```
Internet
  ↓
LoadBalancer (Service)
  ↓
Ingress Controller (Nginx/Traefik)
  ↓
Frontend Service (Nginx)
  ↓
Backend Service (Node.js)
  ↓
PostgreSQL StatefulSet
  ↓
PersistentVolume (Storage)

+ Monitoring Stack (Prometheus/Grafana)
+ AlertManager
+ NetworkPolicies
```

## Step 1: Prepare Container Registry

### Push Images to Registry

```bash
# Login to registry (example: Docker Hub)
docker login

# Build images
docker build -f Dockerfile.backend -t yourusername/consearch-backend:latest .
docker build -f Dockerfile.frontend -t yourusername/consearch-frontend:latest .

# Push images
docker push yourusername/consearch-backend:latest
docker push yourusername/consearch-frontend:latest
```

### Update Image References

Edit `k8s/deployment.yaml`:
```yaml
backend:
  image: yourusername/consearch-backend:latest
  imagePullPolicy: Always

frontend:
  image: yourusername/consearch-frontend:latest
  imagePullPolicy: Always
```

## Step 2: Create Storage Class (if needed)

```bash
# Check available storage classes
kubectl get storageclass

# Create if needed (for Minikube)
cat <<EOF | kubectl apply -f -
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: standard
provisioner: k8s.io/minikube-hostpath
reclaimPolicy: Delete
EOF
```

## Step 3: Deploy Applications

### Create Namespace & Deploy Core Services

```bash
# Create namespace
kubectl create namespace consearch

# Apply deployment manifests
kubectl apply -f k8s/deployment.yaml

# Verify deployment
kubectl get all -n consearch
```

### Deploy Monitoring Stack

```bash
# Apply monitoring manifests
kubectl apply -f k8s/monitoring.yaml

# Verify monitoring
kubectl get all -n consearch | grep -E "prometheus|grafana|alertmanager"
```

## Step 4: Verify Deployment

```bash
# Check pods status
kubectl get pods -n consearch -w

# Check services
kubectl get svc -n consearch

# Check statefulsets
kubectl get statefulsets -n consearch

# Check persistent volumes
kubectl get pvc -n consearch

# View pod events
kubectl describe pod <pod-name> -n consearch

# View logs
kubectl logs deployment/backend -n consearch
kubectl logs statefulset/postgres -n consearch
```

## Step 5: Access Applications

### Port Forwarding

```bash
# Frontend
kubectl port-forward svc/frontend 8080:80 -n consearch
# Access: http://localhost:8080

# Backend
kubectl port-forward svc/backend 3000:3000 -n consearch
# Access: http://localhost:3000

# Prometheus
kubectl port-forward svc/prometheus 9090:9090 -n consearch
# Access: http://localhost:9090

# Grafana
kubectl port-forward svc/grafana 3000:3000 -n consearch
# Access: http://localhost:3000 (admin/admin123)
```

### Via Ingress (Production)

```bash
# Check ingress
kubectl get ingress -n consearch

# Get ingress IP
kubectl get ingress -n consearch -o wide

# Update /etc/hosts (Windows: C:\Windows\System32\drivers\etc\hosts)
<INGRESS_IP> consearch.example.com
```

## Step 6: Setup Ingress (Production)

### Install Nginx Ingress Controller

```bash
# Add helm repo
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

# Install
helm install nginx-ingress ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace
```

### Install Cert-Manager (for HTTPS)

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Wait for cert-manager to be ready
kubectl rollout status deployment/cert-manager -n cert-manager --timeout=5m
```

### Create ClusterIssuer

```bash
cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: your-email@example.com
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
    - http01:
        ingress:
          class: nginx
EOF
```

## Step 7: Scaling & Monitoring

### Check HPA Status

```bash
# View HPA
kubectl get hpa -n consearch

# Watch HPA
kubectl get hpa -n consearch -w

# Get detailed HPA info
kubectl describe hpa backend-hpa -n consearch
```

### Manual Scaling

```bash
# Scale backend to 5 replicas
kubectl scale deployment backend --replicas=5 -n consearch

# Verify
kubectl get deployment backend -n consearch
```

### Monitor Resource Usage

```bash
# View pod metrics
kubectl top pods -n consearch

# View node metrics
kubectl top nodes
```

## Step 8: Database Management

### Access PostgreSQL

```bash
# Connect to database
kubectl exec -it statefulset/postgres -n consearch -- psql -U consearch -d consearch_db

# Run SQL query
kubectl exec -it statefulset/postgres -n consearch -- \
  psql -U consearch -d consearch_db -c "SELECT COUNT(*) FROM events;"
```

### Backup Database

```bash
# Create backup
kubectl exec -it statefulset/postgres -n consearch -- \
  pg_dump -U consearch consearch_db > backup.sql

# Restore from backup
kubectl exec -i statefulset/postgres -n consearch -- \
  psql -U consearch consearch_db < backup.sql
```

## Step 9: Debugging

### View Logs

```bash
# Backend logs
kubectl logs deployment/backend -n consearch -f

# Backend from specific pod
kubectl logs pod/backend-xxxxx -n consearch -f

# Last 50 lines
kubectl logs deployment/backend -n consearch --tail=50

# Previous logs (if pod crashed)
kubectl logs deployment/backend -n consearch --previous
```

### Execute Commands in Pod

```bash
# Interactive shell
kubectl exec -it deployment/backend -n consearch -- /bin/sh

# Run single command
kubectl exec deployment/backend -n consearch -- npm run migrate

# Run on specific pod
kubectl exec -it pod/backend-xxxxx -n consearch -- /bin/sh
```

### Describe Resources

```bash
# Pod details
kubectl describe pod <pod-name> -n consearch

# Deployment details
kubectl describe deployment backend -n consearch

# Service details
kubectl describe svc backend -n consearch

# Events
kubectl get events -n consearch --sort-by='.lastTimestamp'
```

## Step 10: Health Checks & Readiness

### Check Service Health

```bash
# Port forward backend
kubectl port-forward svc/backend 3000:3000 -n consearch

# Check health endpoint
curl http://localhost:3000/health

# Get metrics
curl http://localhost:3000/metrics
```

### Fix Pending Pods

```bash
# Check why pod is pending
kubectl describe pod <pod-name> -n consearch

# Common issues:
# 1. Insufficient resources → add more nodes
# 2. PVC not bound → check storage class
# 3. ImagePullBackOff → check registry credentials

# Check resource requests vs available
kubectl describe nodes
```

## Troubleshooting

### Pod CrashLoopBackOff

```bash
# Check logs
kubectl logs pod/backend-xxxxx -n consearch

# Check events
kubectl describe pod backend-xxxxx -n consearch

# Check resource limits
kubectl top pods -n consearch
```

### Database Connection Issues

```bash
# Check postgres pod
kubectl logs statefulset/postgres -n consearch

# Port forward and test
kubectl port-forward statefulset/postgres 5432:5432 -n consearch

# Connect from host
psql -h localhost -U consearch -d consearch_db
```

### Network Issues

```bash
# Check network policies
kubectl get networkpolicies -n consearch

# Check DNS resolution
kubectl run -it --rm debug --image=busybox --restart=Never -- \
  nslookup postgres.consearch.svc.cluster.local

# Check service endpoints
kubectl get endpoints -n consearch
```

## Cleanup

### Delete Resources

```bash
# Delete entire namespace (removes all resources)
kubectl delete namespace consearch

# Delete specific manifests
kubectl delete -f k8s/deployment.yaml -n consearch
kubectl delete -f k8s/monitoring.yaml -n consearch

# Delete PVC to cleanup data
kubectl delete pvc postgres-pvc -n consearch
```

## Production Checklist

- [ ] Container images scanned for vulnerabilities
- [ ] Resource requests/limits properly set
- [ ] Health checks configured
- [ ] Network policies enabled
- [ ] RBAC roles configured
- [ ] Secrets properly managed (no hardcoded passwords)
- [ ] Storage backups configured
- [ ] Monitoring & alerting setup
- [ ] Log aggregation configured
- [ ] Disaster recovery plan documented
- [ ] Pod disruption budgets set
- [ ] Ingress with SSL/TLS enabled
- [ ] Database replicated/backed up
- [ ] Rate limiting enabled
- [ ] Security scanning in CI/CD

## Useful Links

- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)
- [Prometheus Operator](https://prometheus-operator.dev/)
- [Helm Charts](https://helm.sh/)
- [Kube Config Contexts](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/)

---

For more architecture details, see [CLOUD_NATIVE_ARCHITECTURE.md](CLOUD_NATIVE_ARCHITECTURE.md)

#!/bin/bash

# ============================================
# Consearch App - Deployment Helper Script
# ============================================
# This script provides common deployment commands

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Functions
print_header() {
    echo -e "${GREEN}=== $1 ===${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_info() {
    echo -e "${YELLOW}ℹ️  $1${NC}"
}

# Check prerequisites
check_requirements() {
    print_header "Checking Requirements"
    
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed"
        exit 1
    fi
    print_success "Docker installed"
    
    if ! command -v docker-compose &> /dev/null; then
        print_error "Docker Compose is not installed"
        exit 1
    fi
    print_success "Docker Compose installed"
}

# Docker Compose operations
compose_build() {
    print_header "Building Docker Images"
    docker-compose build
    print_success "Build complete"
}

compose_up() {
    print_header "Starting Services (Docker Compose)"
    docker-compose up -d
    print_success "Services started"
    print_info "Waiting for services to be healthy..."
    sleep 10
    docker-compose ps
}

compose_down() {
    print_header "Stopping Services"
    docker-compose down
    print_success "Services stopped"
}

compose_logs() {
    local service=${1:-""}
    print_header "Viewing Logs"
    if [ -z "$service" ]; then
        docker-compose logs -f
    else
        docker-compose logs -f "$service"
    fi
}

compose_ps() {
    print_header "Service Status"
    docker-compose ps
}

# Database operations
db_migrate() {
    print_header "Running Database Migrations"
    docker-compose exec backend npm run migrate
    print_success "Migration complete"
}

db_backup() {
    local timestamp=$(date +"%Y%m%d_%H%M%S")
    local backup_file="backup_${timestamp}.sql"
    
    print_header "Creating Database Backup"
    docker-compose exec -T postgres pg_dump -U consearch consearch_db > "$backup_file"
    print_success "Backup created: $backup_file"
}

db_restore() {
    local backup_file=${1:-""}
    
    if [ -z "$backup_file" ] || [ ! -f "$backup_file" ]; then
        print_error "Backup file not found: $backup_file"
        echo "Usage: $0 db-restore <backup_file>"
        exit 1
    fi
    
    print_header "Restoring Database"
    docker-compose exec -T postgres psql -U consearch consearch_db < "$backup_file"
    print_success "Database restored"
}

# Health checks
health_check() {
    print_header "Health Checks"
    
    print_info "Checking Backend..."
    if curl -f http://localhost:3000/health > /dev/null 2>&1; then
        print_success "Backend is healthy"
    else
        print_error "Backend health check failed"
    fi
    
    print_info "Checking Frontend..."
    if curl -f http://localhost/health > /dev/null 2>&1; then
        print_success "Frontend is healthy"
    else
        print_error "Frontend health check failed"
    fi
    
    print_info "Checking Prometheus..."
    if curl -f http://localhost:9090/-/ready > /dev/null 2>&1; then
        print_success "Prometheus is healthy"
    else
        print_error "Prometheus health check failed"
    fi
}

# Load testing
load_test() {
    print_header "Running Load Test"
    
    if ! command -v k6 &> /dev/null; then
        print_error "k6 is not installed. Install from https://k6.io/"
        exit 1
    fi
    
    k6 run loadtest.js
}

# Cleanup
cleanup() {
    print_header "Cleaning Up"
    read -p "Remove volumes and data? (y/N) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        docker-compose down -v
        print_success "Cleanup complete"
    else
        print_info "Cleanup cancelled"
    fi
}

# Kubernetes operations
k8s_deploy() {
    print_header "Deploying to Kubernetes"
    
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl is not installed"
        exit 1
    fi
    
    print_info "Creating namespace..."
    kubectl create namespace consearch 2>/dev/null || true
    
    print_info "Applying core deployments..."
    kubectl apply -f k8s/deployment.yaml
    
    print_info "Applying monitoring stack..."
    kubectl apply -f k8s/monitoring.yaml
    
    print_success "Kubernetes deployment complete"
    print_info "Check status with: kubectl get pods -n consearch"
}

k8s_status() {
    print_header "Kubernetes Status"
    kubectl get all -n consearch
}

k8s_logs() {
    local service=${1:-"backend"}
    print_header "Kubernetes Logs: $service"
    kubectl logs -f deployment/$service -n consearch
}

k8s_exec() {
    local service=${1:-"backend"}
    print_header "Executing shell in $service"
    kubectl exec -it deployment/$service -n consearch -- /bin/sh
}

# Display help
show_help() {
    cat << EOF
Consearch App - Deployment Helper

Usage: $0 [COMMAND] [OPTIONS]

Docker Compose Commands:
  compose-build        Build Docker images
  compose-up           Start all services
  compose-down         Stop all services
  compose-logs [svc]   View logs (optional service name)
  compose-ps           Show service status
  
Database Commands:
  db-migrate           Run database migrations
  db-backup            Create database backup
  db-restore <file>    Restore from backup
  
Testing:
  health-check         Run health checks
  load-test            Run k6 load test
  
Kubernetes Commands:
  k8s-deploy           Deploy to Kubernetes
  k8s-status           Show K8s pod status
  k8s-logs [svc]       View K8s pod logs
  k8s-exec [svc]       Execute shell in pod
  
Other:
  check-reqs           Check system requirements
  cleanup              Remove containers & volumes
  help                 Show this help message

Examples:
  $0 compose-up
  $0 compose-logs backend
  $0 db-backup
  $0 health-check
  $0 k8s-deploy
EOF
}

# Main script
main() {
    local command=${1:-"help"}
    
    case "$command" in
        # Docker Compose
        compose-build)
            check_requirements
            compose_build
            ;;
        compose-up)
            check_requirements
            compose_build
            compose_up
            health_check
            ;;
        compose-down)
            compose_down
            ;;
        compose-logs)
            compose_logs "$2"
            ;;
        compose-ps)
            compose_ps
            ;;
        
        # Database
        db-migrate)
            db_migrate
            ;;
        db-backup)
            db_backup
            ;;
        db-restore)
            db_restore "$2"
            ;;
        
        # Testing
        health-check)
            health_check
            ;;
        load-test)
            load_test
            ;;
        
        # Kubernetes
        k8s-deploy)
            k8s_deploy
            ;;
        k8s-status)
            k8s_status
            ;;
        k8s-logs)
            k8s_logs "$2"
            ;;
        k8s-exec)
            k8s_exec "$2"
            ;;
        
        # Other
        check-reqs)
            check_requirements
            ;;
        cleanup)
            cleanup
            ;;
        help)
            show_help
            ;;
        *)
            print_error "Unknown command: $command"
            show_help
            exit 1
            ;;
    esac
}

# Run main
main "$@"

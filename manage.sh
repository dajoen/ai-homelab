#!/bin/bash
# vLLM Multi-Model Management Script

set -e

COMPOSE_DEFAULT="docker-compose.yml"
COMPOSE_FULLSIZE="docker-compose.full-size.yml"
COMPOSE_35B="docker-compose.35b-moe.yml"

function show_usage() {
    cat << EOF
Usage: ./manage.sh [command]

Commands:
    start [variant]     Start services (variants: awq, fullsize, 35b)
    stop                Stop services
    restart             Restart all services
    logs [service]      Show logs (optional: vllm-gpt-oss or vllm-qwen)
    status              Show status and resource usage
    test                Test both endpoints
    cleanup             Stop and remove everything (keeps volumes)
    purge               Stop, remove everything including volumes
    switch [variant]    Switch to different variant

Examples:
    ./manage.sh start               # Start default (AWQ)
    ./manage.sh start fullsize      # Start full-size variant
    ./manage.sh logs vllm-qwen      # Show Qwen logs
    ./manage.sh status              # Show GPU and container status
    ./manage.sh switch 35b          # Switch to 35B MoE
EOF
}

function start_services() {
    local variant=${1:-awq}
    local compose_file=""
    
    case $variant in
        awq|default)
            compose_file=$COMPOSE_DEFAULT
            echo "Starting AWQ variant (default)..."
            ;;
        fullsize|full)
            compose_file=$COMPOSE_FULLSIZE
            echo "Starting full-size variant..."
            ;;
        35b|moe)
            compose_file=$COMPOSE_35B
            echo "Starting 35B MoE variant..."
            ;;
        *)
            echo "Unknown variant: $variant"
            echo "Valid options: awq, fullsize, 35b"
            exit 1
            ;;
    esac
    
    docker compose -f "$compose_file" up -d
    echo "Services starting... Use './manage.sh logs' to monitor"
}

function stop_services() {
    echo "Stopping services..."
    docker compose down 2>/dev/null || true
    docker compose -f "$COMPOSE_FULLSIZE" down 2>/dev/null || true
    docker compose -f "$COMPOSE_35B" down 2>/dev/null || true
    echo "Services stopped"
}

function restart_services() {
    echo "Restarting services..."
    docker compose restart
    echo "Services restarted"
}

function show_logs() {
    local service=$1
    if [ -z "$service" ]; then
        docker compose logs -f
    else
        docker compose logs -f "$service"
    fi
}

function show_status() {
    echo "=== GPU Status ==="
    nvidia-smi --query-gpu=name,memory.used,memory.free,memory.total --format=csv
    
    echo -e "\n=== Container Status ==="
    docker compose ps
    
    echo -e "\n=== Memory Usage ==="
    docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}"
    
    echo -e "\n=== Endpoints ==="
    echo "gpt-oss-120b: http://spark-06ed:8000"
    echo "Qwen:         http://spark-06ed:8001"
}

function test_endpoints() {
    echo "Testing gpt-oss-120b endpoint..."
    if curl -s http://localhost:8000/v1/models > /dev/null; then
        echo "✓ gpt-oss-120b: OK"
        curl -s http://localhost:8000/v1/models | jq -r '.data[0].id'
    else
        echo "✗ gpt-oss-120b: Not responding"
    fi
    
    echo -e "\nTesting Qwen endpoint..."
    if curl -s http://localhost:8001/v1/models > /dev/null; then
        echo "✓ Qwen: OK"
        curl -s http://localhost:8001/v1/models | jq -r '.data[0].id'
    else
        echo "✗ Qwen: Not responding"
    fi
}

function cleanup() {
    echo "Cleaning up (keeping volumes)..."
    stop_services
    echo "Cleanup complete. Models cached in volume."
}

function purge() {
    echo "WARNING: This will remove downloaded models (~120GB)"
    read -p "Are you sure? (yes/no): " confirm
    if [ "$confirm" = "yes" ]; then
        echo "Purging everything..."
        docker compose down -v 2>/dev/null || true
        docker compose -f "$COMPOSE_FULLSIZE" down -v 2>/dev/null || true
        docker compose -f "$COMPOSE_35B" down -v 2>/dev/null || true
        echo "Purge complete"
    else
        echo "Purge cancelled"
    fi
}

function switch_variant() {
    local variant=$1
    if [ -z "$variant" ]; then
        echo "Error: Variant required"
        echo "Usage: ./manage.sh switch [awq|fullsize|35b]"
        exit 1
    fi
    
    echo "Switching to $variant variant..."
    stop_services
    sleep 2
    start_services "$variant"
}

# Main
case ${1:-} in
    start)
        start_services "$2"
        ;;
    stop)
        stop_services
        ;;
    restart)
        restart_services
        ;;
    logs)
        show_logs "$2"
        ;;
    status)
        show_status
        ;;
    test)
        test_endpoints
        ;;
    cleanup)
        cleanup
        ;;
    purge)
        purge
        ;;
    switch)
        switch_variant "$2"
        ;;
    help|--help|-h)
        show_usage
        ;;
    *)
        show_usage
        exit 1
        ;;
esac

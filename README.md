# vLLM Multi-Model Setup

Optimized Docker Compose configurations for running multiple LLMs on NVIDIA GB10 (121.69 GB VRAM).

## Hardware Specs
- **GPU**: NVIDIA GB10 with 121.69 GB VRAM
- **System RAM**: 127.6 GB
- **Models**: OpenAI gpt-oss-120b + Qwen 3.6 variants

## Available Configurations

### 1. Default: AWQ Quantized (Recommended)
**File**: `docker-compose.yml`

**Memory usage**: ~85-90 GB (leaves 30-35 GB headroom)
- gpt-oss-120b: ~67 GB (55% utilization)
- Qwen 3.6-27B-AWQ: ~18 GB (15% utilization, int4 quantized)

**Best for**: Balanced performance, maximum stability, long context KV cache

### 2. Full-Size Qwen
**File**: `docker-compose.full-size.yml`

**Memory usage**: ~105-115 GB (tight fit)
- gpt-oss-120b: ~61 GB (50% utilization)
- Qwen 3.6-27B: ~43 GB (35% utilization, FP16)

**Best for**: Maximum model quality, less KV cache headroom

### 3. Qwen 35B MoE
**File**: `docker-compose.35b-moe.yml`

**Memory usage**: ~95-100 GB
- gpt-oss-120b: ~61 GB (50% utilization)
- Qwen 3.6-35B-A3B: ~36 GB (30% utilization, MoE with 3B active)

**Best for**: Maximum coding capability, top-tier agentic workflows

## Setup Instructions

### 1. Cleanup existing containers
```bash
# Stop and remove current containers
docker stop $(docker ps -q)
docker rm $(docker ps -aq)
```

### 2. Choose configuration and start
```bash
# Default (AWQ - recommended)
docker compose up -d

# Or full-size variant
docker compose -f docker-compose.full-size.yml up -d

# Or 35B MoE variant
docker compose -f docker-compose.35b-moe.yml up -d
```

### 3. Monitor startup
```bash
# Watch both containers start
docker compose logs -f

# Check health status
docker compose ps
```

## Usage

### Endpoints
- **gpt-oss-120b**: http://spark-06ed:8000
- **Qwen**: http://spark-06ed:8001

### Test endpoints
```bash
# Check models
curl http://spark-06ed:8000/v1/models
curl http://spark-06ed:8001/v1/models

# Test inference
curl http://spark-06ed:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "openai/gpt-oss-120b",
    "messages": [{"role": "user", "content": "Hello!"}],
    "max_tokens": 100
  }'
```

### OpenCode configuration
```yaml
# ~/.config/opencode/config.yaml
models:
  gpt-oss:
    base_url: "http://spark-06ed:8000/v1"
    model: "openai/gpt-oss-120b"
  qwen:
    base_url: "http://spark-06ed:8001/v1"
    model: "Qwen/Qwen3.6-27B-AWQ"  # or Qwen/Qwen3.6-27B or Qwen/Qwen3.6-35B-A3B
```

## Management

### View logs
```bash
# All services
docker compose logs -f

# Specific service
docker compose logs -f vllm-gpt-oss
docker compose logs -f vllm-qwen
```

### Restart services
```bash
# Restart all
docker compose restart

# Restart specific
docker compose restart vllm-qwen
```

### Stop services
```bash
# Stop all (containers remain)
docker compose stop

# Stop and remove
docker compose down

# Stop, remove, and cleanup volumes
docker compose down -v
```

### Resource monitoring
```bash
# GPU usage
nvidia-smi

# Container stats
docker stats

# Memory usage per container
docker stats --no-stream --format "table {{.Name}}\t{{.MemUsage}}"
```

## Switching Configurations

```bash
# Stop current setup
docker compose down

# Start different config
docker compose -f docker-compose.35b-moe.yml up -d
```

## Troubleshooting

### OOM errors
If you get out-of-memory errors:
1. Lower `gpu-memory-utilization` values in the compose file
2. Use the AWQ variant instead of full-size
3. Check `docker stats` for memory usage

### Slow startup
- First run downloads models (~120GB total)
- Subsequent starts are fast (models cached in volume)
- Check logs: `docker compose logs -f`

### Health checks failing
- Wait longer (models take 2-4 minutes to load)
- Check logs for errors
- Verify GPU is accessible: `nvidia-smi`

## Performance Notes

**Context lengths**:
- gpt-oss-120b: 131K tokens
- Qwen AWQ: 262K tokens
- Qwen full-size: 131K tokens (limited by memory)
- Qwen 35B MoE: 262K tokens

**KV cache headroom** (approx):
- AWQ config: ~30-35 GB → excellent for long contexts
- Full-size config: ~10-15 GB → moderate contexts
- 35B MoE config: ~20-25 GB → good for long contexts

## Volume Management

Models are cached in `huggingface-cache` volume:
```bash
# Check volume location
docker volume inspect vllm-multi-model_huggingface-cache

# Cleanup (removes downloaded models!)
docker compose down -v
```

## Resource Allocation Summary

| Config | gpt-oss | Qwen | Total | Headroom |
|--------|---------|------|-------|----------|
| AWQ (default) | 67 GB | 18 GB | 85 GB | 36 GB ✅ |
| Full-size | 61 GB | 43 GB | 104 GB | 17 GB ⚠️ |
| 35B MoE | 61 GB | 36 GB | 97 GB | 24 GB ✅ |

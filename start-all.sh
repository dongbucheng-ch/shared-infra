#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

usage() {
  cat <<'EOF'
Usage:
  ./start-all.sh        # 默认只启动 core（sql + nosql + cache + object）
  ./start-all.sh --all  # 启动全部 profile
EOF
}

full_mode=0
case "${1:-}" in
  "")
    ;;
  --all)
    full_mode=1
    ;;
  -h|--help)
    usage
    exit 0
    ;;
  *)
    echo "Unknown argument: $1"
    usage
    exit 1
    ;;
esac

if [[ ! -f ".env" ]]; then
  cp .env.example .env
fi

compose=(docker compose -p shared-infra --env-file .env -f compose.yaml)

if [[ "$full_mode" -eq 1 ]]; then
  "${compose[@]}" \
    --profile sql --profile nosql --profile cache --profile object \
    --profile gis --profile vector-lite --profile vector-milvus --profile search up -d
else
  "${compose[@]}" \
    --profile sql --profile nosql --profile cache --profile object up -d
fi

"${compose[@]}" ps

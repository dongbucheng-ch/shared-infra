#!/usr/bin/env bash
set -euo pipefail

running_ids=$(docker ps -q | xargs -r docker inspect --format '{{.Image}}' | sort -u)
all_ids=$(docker ps -a -q | xargs -r docker inspect --format '{{.Image}}' | sort -u)

echo "== Image 分类明细 =="
docker image ls --format '{{.ID}}|{{.Repository}}|{{.Tag}}|{{.Size}}|{{.CreatedSince}}' | while IFS='|' read -r sid repo tag size created; do
  full=$(docker image inspect --format '{{.Id}}' "$sid" 2>/dev/null)
  st="unused"
  if echo "$all_ids" | grep -q "$full"; then st="used"; fi
  if echo "$running_ids" | grep -q "$full"; then st="running"; fi

  category="other"
  case "$repo" in
    alpine|busybox) category="base_os" ;;
    postgres|postgis/postgis|pgvector/pgvector|mysql|mongo|redis|valkey/valkey|minio/minio|quay.io/minio/minio) category="data_storage" ;;
    milvusdb/milvus) category="vector_db" ;;
    rabbitmq|hashicorp/consul|quay.io/coreos/etcd) category="middleware_discovery" ;;
    elasticsearch) category="search_analytics" ;;
    cloudflare/cloudflared|cf-warp-rotate-warp) category="network_proxy" ;;
    calciumion/new-api|openclaw) category="custom_app" ;;
  esac
  printf '%-22s | %-7s | %-56s | %-8s | %s\n' "$category" "$st" "$repo:$tag" "$size" "$created"
done | sort

echo

echo "== 同仓库多版本（候选冗余） =="
docker image ls --format '{{.Repository}} {{.Tag}} {{.ID}} {{.Size}}' \
| awk '{repo=$1; tag=$2; id=$3; size=$4; rows[repo]=rows[repo]"\n  - "tag" ("id", "size")"; cnt[repo]++} END {for (r in cnt) if (cnt[r]>1) print r rows[r]"\n"}' \
| sed '/^$/d'

echo
echo "== Docker 磁盘占用汇总 =="
docker system df

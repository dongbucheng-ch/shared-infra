# Shared Docker Infra

目标：把数据库/中间件/向量库做成公共基础设施，项目按网络复用，避免“每个项目都新建一套容器和镜像”。

## 统一命令前缀

以下所有命令都在 `/Users/dongbucheng/docker-shared` 目录执行，并统一使用：

```bash
docker compose -p shared-infra --env-file .env -f compose.yaml <subcommand>
```

## 目录结构

- `compose.yaml`: 公共基础服务编排
- `.env.example`: 镜像版本、端口、账号密码模板
- `Makefile`: 可选封装（如不需要可忽略）
- `templates/project.compose.override.example.yaml`: 业务项目复用示例
- `scripts/image-audit.sh`: 镜像分类与冗余审计

## 1) 初始化

```bash
cd /Users/dongbucheng/docker-shared
test -f .env || cp .env.example .env
docker compose -p shared-infra --env-file .env -f compose.yaml config
```

会生成 `.env`，请先修改密码等敏感项。

## 2) 启动公共服务（按需）

```bash
# 核心数据层：postgres/mysql/mongo/valkey/minio
docker compose -p shared-infra --env-file .env -f compose.yaml \
  --profile sql --profile nosql --profile cache --profile object up -d

# GIS
docker compose -p shared-infra --env-file .env -f compose.yaml --profile gis up -d

# 搜索分析
docker compose -p shared-infra --env-file .env -f compose.yaml --profile search up -d

# 向量（轻量）
docker compose -p shared-infra --env-file .env -f compose.yaml --profile vector-lite up -d

# 向量（Milvus 全套）
docker compose -p shared-infra --env-file .env -f compose.yaml --profile vector-milvus up -d
```

## 3) 一键启动（脚本）

```bash
cd /Users/dongbucheng/docker-shared
./start-all.sh          # 默认只启动 core（sql + nosql + cache + object）
./start-all.sh --all    # 启动全部 profile（含 vector/search/gis）
```

> 说明：默认端口使用迁移端口（如 `15432`、`13306`），避免和你当前在跑的旧容器冲突。迁移完成后可改回标准端口。

## 4) 业务项目如何复用（关键）

在业务项目 compose 中：

1. 添加 `external` 网络 `shared-net`
2. 应用服务接入该网络
3. 连接字符串指向公共服务容器名（如 `shared-postgres:5432`）

参考：`templates/project.compose.override.example.yaml`

## 5) 日常运维（纯 docker compose）

```bash
# 查看状态
docker compose -p shared-infra --env-file .env -f compose.yaml ps

# 查看日志（示例：postgres）
docker compose -p shared-infra --env-file .env -f compose.yaml logs -f --tail=200 postgres

# 停止（保留容器）
docker compose -p shared-infra --env-file .env -f compose.yaml stop

# 下线（保留命名卷数据）
docker compose -p shared-infra --env-file .env -f compose.yaml down
```

## 6) 最小备份（Postgres + MySQL）

```bash
cd /Users/dongbucheng/docker-shared
./scripts/backup-core.sh
```

默认写入 `backups/` 目录。可通过环境变量覆盖：

```bash
BACKUP_DIR=/tmp/db-backups ./scripts/backup-core.sh
```

脚本会优先读取环境变量，其次读取 `.env`。MySQL 备份默认使用 `root`，也可显式指定：

```bash
MYSQL_BACKUP_USER=root MYSQL_BACKUP_PASSWORD=your_password ./scripts/backup-core.sh
```

## 7) 镜像管理建议

```bash
# 查看分类、冗余、多版本
./scripts/image-audit.sh

# 清理 dangling 镜像（安全）
docker image prune -f

# 清理所有未被容器引用镜像（谨慎）
docker image prune -a -f
```

## 8) 迁移顺序（推荐）

1. 先启动 shared-infra（新端口）
2. 从旧容器导出数据并导入 shared-infra
3. 逐个项目把 DB 连接切到 `shared-*` 容器名
4. 项目验证稳定后，停用旧容器与旧镜像

## 当前你的冗余重点（基于当前盘点）

- MySQL 多版本：`mysql:8.0` + `mysql:8.0.39`
- 缓存已统一 Valkey：建议逐步清理遗留 Redis 镜像（如 `redis:6` / `redis:7-alpine`）
- MinIO 双来源：`minio/minio` + `quay.io/minio/minio`
- 向量双路线：`pgvector` 与 `milvus`（可按业务规模二选一，或保留一主一备）

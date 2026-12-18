# High-Availability Database Failover and Connection Proxy Setup (Thiết lập Database Failover sẵn sàng cao và Connection Proxy)

> **Category / Danh mục:** Cloud, DevOps & Platform | **Repository:** `vbc-official/dvo-database-proxy-failover-ha` | **License:** MIT

- **EN:** Configures connection pooling (PgBouncer, RDS Proxy, ProxySQL) and automated primary-replica failover with Patroni or managed multi-AZ databases for high availability.
- **VI:** **Thiết lập Database Failover sẵn sàng cao và Connection Proxy** - Cấu hình connection pooling (PgBouncer, RDS Proxy, ProxySQL) và chuyển đổi dự phòng primary-replica tự động với Patroni hoặc dịch vụ đa vùng để đạt tính sẵn sàng cao.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **High-Availability Database Failover and Connection Proxy Setup** (**Thiết lập Database Failover sẵn sàng cao và Connection Proxy**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Serverless functions or autoscaling microservices exhaust PostgreSQL/MySQL max_connections during traffic spikes.
- Database failovers leave applications stuck on stale DNS entries or hung TCP sockets for minutes.
- Implementing read-write splitting and zero-downtime connection draining.

**Sample Prompts (EN / VI):**
- *"Use `dvo-database-proxy-failover-ha` to execute High-Availability Database Failover and Connection Proxy Setup for my current project."*
- *"Áp dụng skill `dvo-database-proxy-failover-ha` (Thiết lập Database Failover sẵn sàng cao và Connection Proxy) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for High-Availability Database Failover and Connection Proxy Setup."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Place a lightweight connection pooler (PgBouncer / RDS Proxy / ProxySQL) between bursty app tiers and the database so thousands of client connections multiplex onto dozens of backend connections.
- Use transaction pooling for stateless apps (with prepared-statement compatibility checked) and session pooling only when session-level features are required.
- Prevent split-brain in self-managed HA using distributed consensus (Patroni + etcd/Consul) and synchronous/semi-synchronous replication where zero data loss is required.

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Database Engine** | PostgreSQL (Patroni/RDS/Cloud SQL) or MySQL/MariaDB (ProxySQL/Aurora). |
| **Connection Profile** | Max app instances, pool size per instance, and DB max_connections limit. |
| **Pool Mode & Compatibility** | Transaction vs Session pooling, ORM (Prisma, SQLAlchemy, TypeORM) prepared statements. |
| **Failover SLA** | Target automatic failover time (< 30-60s) and read-replica routing requirements. |

**Sample JSON Payload (`input.json`):**
```json
{
  "Database Engine": "<PostgreSQL (Patroni/RDS/Cloud SQL) or MySQL/Mari>",
  "Connection Profile": "<Max app instances, pool size per instance, and D>",
  "Pool Mode & Compatibility": "<Transaction vs Session pooling, ORM (Prisma, SQL>",
  "Failover SLA": "<Target automatic failover time (< 30-60s) and re>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

### Step 1: Size Connection Pools and DB Limits
  - Calculate total backend connections: default_pool_size per DB <= (DB max_connections - reserved_superuser) * 0.8.
  - Set max_client_conn high enough to absorb bursty app pods without immediate refusal.

### Step 2: Configure Connection Proxy (PgBouncer / RDS Proxy / ProxySQL)
  - Deploy PgBouncer in transaction mode (set max_prepared_statements > 0 in PgBouncer 1.21+ or disable client prepared statements if older).
  - Configure server_idle_timeout, query_wait_timeout, and TLS between app -> proxy -> DB.

### Step 3: Harden Multi-AZ / Patroni Failover
  - Verify automated failover healthchecks, fencing, and low DNS TTL (or VIP/HAProxy routing to Patroni REST API /primary).
  - Ensure application DB drivers configure connect_timeout (e.g., 5s) and tcp_keepalives so dead sockets fail fast.

### Step 4: Separate Read-Only Traffic (Optional)
  - Route analytical or heavy read queries to a read-replica endpoint with replication-lag monitoring.
  - Keep read-after-write critical queries strictly on the primary.

### Step 5: Run Live Failover and Connection Storm Drill
  - Simulate a burst of 500+ concurrent client connections and verify DB CPU/memory stay stable.
  - Trigger a controlled primary failover under synthetic load and measure total recovery time and error count.

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- PostgreSQL rule of thumb: optimal active backend connections ~= (2 * CPU_cores) + disk_spindles; use PgBouncer for concurrency above that.
- Always set query_wait_timeout in PgBouncer so stalled requests fail fast instead of queueing indefinitely.
- Set app DB connect_timeout <= 5s and statement_timeout explicitly so runaway queries cannot lock connection pools.

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Using PgBouncer transaction pooling with older ORMs/drivers that rely on named prepared statements without disabling them or upgrading PgBouncer >= 1.21.
- [!] Using LISTEN/NOTIFY or advisory locks over transaction-pooled connections, which silently break when backend connections switch.
- [!] Caching DB DNS lookups forever inside JVM/Node connection pools, causing apps to keep hitting the old demoted primary after failover.

### Verification Checklist
- [ ] Connection pooler config (PgBouncer / RDS Proxy / ProxySQL) with TLS and timeouts
- [ ] Calculated client-to-backend connection sizing sheet
- [ ] Application driver timeout and DNS-TTL refresh configuration
- [ ] Tested controlled failover drill with measured recovery time

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/dvo-database-proxy-failover-ha.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\dvo-database-proxy-failover-ha` (Windows) or `~/.gemini/config/plugins/dvo-database-proxy-failover-ha` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/dvo-database-proxy-failover-ha/` into `.agents/skills/dvo-database-proxy-failover-ha` or `.claude/skills/dvo-database-proxy-failover-ha`.

### Repository Layout / Cấu trúc tệp
```text
dvo-database-proxy-failover-ha/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/dvo-database-proxy-failover-ha/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).

---
name: dvo-database-proxy-failover-ha
description: >-
  Use when: Serverless functions or autoscaling microservices exhaust PostgreSQL/MySQL max_connections during traffic spikes. Configures connection pooling (PgBouncer, RDS Proxy, ProxySQL) and automated primary-replica failover with Patroni or managed multi-AZ databases for high availability. Produces: Connection pooler config (PgBouncer / RDS Proxy / ProxySQL) with TLS and timeouts. | Kích hoạt khi cần: Thiết lập Database Failover sẵn sàng cao và Connection Proxy - Cấu hình connection pooling (PgBouncer, RDS Proxy, ProxySQL) và chuyển đổi dự phòng primary-replica tự động với Patroni hoặc dịch vụ đa vùng để đạt tính sẵn sàng cao..
---

# High-Availability Database Failover and Connection Proxy Setup (Thiết lập Database Failover sẵn sàng cao và Connection Proxy)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Cloud, DevOps & Platform | **Repository:** `vbc-official/dvo-database-proxy-failover-ha`
> **VI Summary:** Cấu hình connection pooling (PgBouncer, RDS Proxy, ProxySQL) và chuyển đổi dự phòng primary-replica tự động với Patroni hoặc dịch vụ đa vùng để đạt tính sẵn sàng cao.

## 1. When to Use / Khi nào kích hoạt
- Serverless functions or autoscaling microservices exhaust PostgreSQL/MySQL max_connections during traffic spikes.
- Database failovers leave applications stuck on stale DNS entries or hung TCP sockets for minutes.
- Implementing read-write splitting and zero-downtime connection draining.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Place a lightweight connection pooler (PgBouncer / RDS Proxy / ProxySQL) between bursty app tiers and the database so thousands of client connections multiplex onto dozens of backend connections.
- Use transaction pooling for stateless apps (with prepared-statement compatibility checked) and session pooling only when session-level features are required.
- Prevent split-brain in self-managed HA using distributed consensus (Patroni + etcd/Consul) and synchronous/semi-synchronous replication where zero data loss is required.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Database Engine** | PostgreSQL (Patroni/RDS/Cloud SQL) or MySQL/MariaDB (ProxySQL/Aurora). |
| **Connection Profile** | Max app instances, pool size per instance, and DB max_connections limit. |
| **Pool Mode & Compatibility** | Transaction vs Session pooling, ORM (Prisma, SQLAlchemy, TypeORM) prepared statements. |
| **Failover SLA** | Target automatic failover time (< 30-60s) and read-replica routing requirements. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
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

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- PostgreSQL rule of thumb: optimal active backend connections ~= (2 * CPU_cores) + disk_spindles; use PgBouncer for concurrency above that.
- Always set query_wait_timeout in PgBouncer so stalled requests fail fast instead of queueing indefinitely.
- Set app DB connect_timeout <= 5s and statement_timeout explicitly so runaway queries cannot lock connection pools.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Using PgBouncer transaction pooling with older ORMs/drivers that rely on named prepared statements without disabling them or upgrading PgBouncer >= 1.21.
- [!] Using LISTEN/NOTIFY or advisory locks over transaction-pooled connections, which silently break when backend connections switch.
- [!] Caching DB DNS lookups forever inside JVM/Node connection pools, causing apps to keep hitting the old demoted primary after failover.

### Verification Checklist
- [ ] Connection pooler config (PgBouncer / RDS Proxy / ProxySQL) with TLS and timeouts
- [ ] Calculated client-to-backend connection sizing sheet
- [ ] Application driver timeout and DNS-TTL refresh configuration
- [ ] Tested controlled failover drill with measured recovery time

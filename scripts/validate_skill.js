#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");

const SKILL_SPEC = {
  "id": "149",
  "slug": "dvo-database-proxy-failover-ha",
  "title": "High-Availability Database Failover and Connection Proxy Setup",
  "description": "Configures connection pooling (PgBouncer, RDS Proxy, ProxySQL) and automated primary-replica failover with Patroni or managed multi-AZ databases for high availability.",
  "category": "Cloud, DevOps & Platform",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Database Engine",
      "detail": "PostgreSQL (Patroni/RDS/Cloud SQL) or MySQL/MariaDB (ProxySQL/Aurora)."
    },
    {
      "field": "Connection Profile",
      "detail": "Max app instances, pool size per instance, and DB max_connections limit."
    },
    {
      "field": "Pool Mode & Compatibility",
      "detail": "Transaction vs Session pooling, ORM (Prisma, SQLAlchemy, TypeORM) prepared statements."
    },
    {
      "field": "Failover SLA",
      "detail": "Target automatic failover time (< 30-60s) and read-replica routing requirements."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Size Connection Pools and DB Limits",
      "actions": [
        "Calculate total backend connections: default_pool_size per DB <= (DB max_connections - reserved_superuser) * 0.8.",
        "Set max_client_conn high enough to absorb bursty app pods without immediate refusal."
      ]
    },
    {
      "stepTitle": "Configure Connection Proxy (PgBouncer / RDS Proxy / ProxySQL)",
      "actions": [
        "Deploy PgBouncer in transaction mode (set max_prepared_statements > 0 in PgBouncer 1.21+ or disable client prepared statements if older).",
        "Configure server_idle_timeout, query_wait_timeout, and TLS between app -> proxy -> DB."
      ]
    },
    {
      "stepTitle": "Harden Multi-AZ / Patroni Failover",
      "actions": [
        "Verify automated failover healthchecks, fencing, and low DNS TTL (or VIP/HAProxy routing to Patroni REST API /primary).",
        "Ensure application DB drivers configure connect_timeout (e.g., 5s) and tcp_keepalives so dead sockets fail fast."
      ]
    },
    {
      "stepTitle": "Separate Read-Only Traffic (Optional)",
      "actions": [
        "Route analytical or heavy read queries to a read-replica endpoint with replication-lag monitoring.",
        "Keep read-after-write critical queries strictly on the primary."
      ]
    },
    {
      "stepTitle": "Run Live Failover and Connection Storm Drill",
      "actions": [
        "Simulate a burst of 500+ concurrent client connections and verify DB CPU/memory stay stable.",
        "Trigger a controlled primary failover under synthetic load and measure total recovery time and error count."
      ]
    }
  ],
  "rules": [
    "PostgreSQL rule of thumb: optimal active backend connections ~= (2 * CPU_cores) + disk_spindles; use PgBouncer for concurrency above that.",
    "Always set query_wait_timeout in PgBouncer so stalled requests fail fast instead of queueing indefinitely.",
    "Set app DB connect_timeout <= 5s and statement_timeout explicitly so runaway queries cannot lock connection pools."
  ],
  "pitfalls": [
    "Using PgBouncer transaction pooling with older ORMs/drivers that rely on named prepared statements without disabling them or upgrading PgBouncer >= 1.21.",
    "Using LISTEN/NOTIFY or advisory locks over transaction-pooled connections, which silently break when backend connections switch.",
    "Caching DB DNS lookups forever inside JVM/Node connection pools, causing apps to keep hitting the old demoted primary after failover."
  ],
  "checklist": [
    "Connection pooler config (PgBouncer / RDS Proxy / ProxySQL) with TLS and timeouts",
    "Calculated client-to-backend connection sizing sheet",
    "Application driver timeout and DNS-TTL refresh configuration",
    "Tested controlled failover drill with measured recovery time"
  ]
};

function buildTemplate() {
  const tpl = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    tpl[item.field] = "";
  }
  return tpl;
}

function validateInput(payload) {
  const present = [];
  const missing = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const val = payload[item.field];
    if (val === undefined || val === null || String(val).trim() === "") missing.push(item.field);
    else present.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const score = total > 0 ? Math.round((present.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missing.length === 0, readinessPercent: score, presentFields: present, missingFields: missing };
}

function main() {
  const args = process.argv.slice(2);
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const target = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(target, JSON.stringify(buildTemplate(), null, 2) + "\n", "utf8");
    console.log("Created template:", target);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const result = validateInput(JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")));
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  if (args.includes("--checklist")) {
    SKILL_SPEC.checklist.forEach((item, i) => console.log(`${i + 1}. [ ] ${item}`));
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    requiredFields: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (require.main === module) {
  main();
}

module.exports = { SKILL_SPEC, buildTemplate, validateInput };

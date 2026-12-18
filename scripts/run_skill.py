#!/usr/bin/env python3
"""Python runner and input validator for dvo-database-proxy-failover-ha."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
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
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())

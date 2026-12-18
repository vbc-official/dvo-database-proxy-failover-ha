#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="149"
SKILL_SLUG="dvo-database-proxy-failover-ha"
REPO_URL="https://github.com/vbc-official/dvo-database-proxy-failover-ha.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Database Engine" "PostgreSQL (Patroni/RDS/Cloud SQL) or MySQL/MariaDB (ProxySQL/Aurora)."
  printf '  - %s: %s\n' "Connection Profile" "Max app instances, pool size per instance, and DB max_connections limit."
  printf '  - %s: %s\n' "Pool Mode & Compatibility" "Transaction vs Session pooling, ORM (Prisma, SQLAlchemy, TypeORM) prepared statements."
  printf '  - %s: %s\n' "Failover SLA" "Target automatic failover time (< 30-60s) and read-replica routing requirements."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Connection pooler config (PgBouncer / RDS Proxy / ProxySQL) with TLS and timeouts"
  printf '%s\n' "2. [ ] Calculated client-to-backend connection sizing sheet"
  printf '%s\n' "3. [ ] Application driver timeout and DNS-TTL refresh configuration"
  printf '%s\n' "4. [ ] Tested controlled failover drill with measured recovery time"
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Size Connection Pools and DB Limits"
  printf '   - %s\n' "Calculate total backend connections: default_pool_size per DB <= (DB max_connections - reserved_superuser) * 0.8."
  printf '   - %s\n' "Set max_client_conn high enough to absorb bursty app pods without immediate refusal."
  printf '%s\n' "2. Configure Connection Proxy (PgBouncer / RDS Proxy / ProxySQL)"
  printf '   - %s\n' "Deploy PgBouncer in transaction mode (set max_prepared_statements > 0 in PgBouncer 1.21+ or disable client prepared statements if older)."
  printf '   - %s\n' "Configure server_idle_timeout, query_wait_timeout, and TLS between app -> proxy -> DB."
  printf '%s\n' "3. Harden Multi-AZ / Patroni Failover"
  printf '   - %s\n' "Verify automated failover healthchecks, fencing, and low DNS TTL (or VIP/HAProxy routing to Patroni REST API /primary)."
  printf '   - %s\n' "Ensure application DB drivers configure connect_timeout (e.g., 5s) and tcp_keepalives so dead sockets fail fast."
  printf '%s\n' "4. Separate Read-Only Traffic (Optional)"
  printf '   - %s\n' "Route analytical or heavy read queries to a read-replica endpoint with replication-lag monitoring."
  printf '   - %s\n' "Keep read-after-write critical queries strictly on the primary."
  printf '%s\n' "5. Run Live Failover and Connection Storm Drill"
  printf '   - %s\n' "Simulate a burst of 500+ concurrent client connections and verify DB CPU/memory stay stable."
  printf '   - %s\n' "Trigger a controlled primary failover under synthetic load and measure total recovery time and error count."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "PostgreSQL rule of thumb: optimal active backend connections ~= (2 * CPU_cores) + disk_spindles; use PgBouncer for concurrency above that."
  printf '  * %s\n' "Always set query_wait_timeout in PgBouncer so stalled requests fail fast instead of queueing indefinitely."
  printf '  * %s\n' "Set app DB connect_timeout <= 5s and statement_timeout explicitly so runaway queries cannot lock connection pools."
    ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac

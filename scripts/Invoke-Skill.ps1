<#
.SYNOPSIS
PowerShell runner for standalone skill repository dvo-database-proxy-failover-ha.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/dvo-database-proxy-failover-ha'
)

$ErrorActionPreference = 'Stop'
$SkillId = '149'
$SkillSlug = 'dvo-database-proxy-failover-ha'
$RepoUrl = 'https://github.com/vbc-official/dvo-database-proxy-failover-ha.git'

$RequiredInputs = @(
    @{ Field = 'Database Engine'; Detail = 'PostgreSQL (Patroni/RDS/Cloud SQL) or MySQL/MariaDB (ProxySQL/Aurora).' },
    @{ Field = 'Connection Profile'; Detail = 'Max app instances, pool size per instance, and DB max_connections limit.' },
    @{ Field = 'Pool Mode & Compatibility'; Detail = 'Transaction vs Session pooling, ORM (Prisma, SQLAlchemy, TypeORM) prepared statements.' },
    @{ Field = 'Failover SLA'; Detail = 'Target automatic failover time (< 30-60s) and read-replica routing requirements.' }
)
$Checklist = @(
    'Connection pooler config (PgBouncer / RDS Proxy / ProxySQL) with TLS and timeouts',
    'Calculated client-to-backend connection sizing sheet',
    'Application driver timeout and DNS-TTL refresh configuration',
    'Tested controlled failover drill with measured recovery time'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'High-Availability Database Failover and Connection Proxy Setup'
            Category = 'Cloud, DevOps & Platform'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}

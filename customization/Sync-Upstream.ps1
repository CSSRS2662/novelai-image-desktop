#Requires -Version 5.1

<#
.SYNOPSIS
    将作者的最新 main 分支安全合并到 custom/main。

.DESCRIPTION
    本脚本要求从干净的 custom/main 工作区运行。它会更新本地 main，
    再将 main 合并到 custom/main，并默认重装依赖、运行类型检查、测试和构建。

.PARAMETER SkipInstall
    跳过 npm ci。仅在 package-lock.json 没有变化且现有依赖可信时使用。

.PARAMETER SkipValidation
    跳过 typecheck、test 和 build。不建议在准备提交或发布时使用。

.EXAMPLE
    .\customization\Sync-Upstream.ps1

    获取上游更新、合并并执行完整验证。

.EXAMPLE
    .\customization\Sync-Upstream.ps1 -SkipInstall

    保留现有 node_modules，然后执行合并和验证。
#>

[CmdletBinding()]
param(
    [switch]$SkipInstall,

    [switch]$SkipValidation
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-GitCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$ArgumentList
    )

    & git @ArgumentList
    if ($LASTEXITCODE -ne 0) {
        throw "git 命令失败：git $($ArgumentList -join ' ')"
    }
}

function Invoke-NpmCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$ArgumentList
    )

    & npm @ArgumentList
    if ($LASTEXITCODE -ne 0) {
        throw "npm 命令失败：npm $($ArgumentList -join ' ')"
    }
}

function Write-Stage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

$RepositoryRoot = Split-Path -Parent $PSScriptRoot
$NpmCachePath = Join-Path -Path $PSScriptRoot -ChildPath '.npm-cache'

Push-Location -LiteralPath $RepositoryRoot
try {
    if (-not (Get-Command -Name git -ErrorAction SilentlyContinue)) {
        throw '未找到 git，请先安装 Git 并加入 PATH。'
    }

    if (-not (Get-Command -Name npm -ErrorAction SilentlyContinue)) {
        throw '未找到 npm，请先安装 Node.js 并加入 PATH。'
    }

    $CurrentBranch = (& git branch --show-current).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw '无法读取当前 Git 分支。'
    }

    if ($CurrentBranch -ne 'custom/main') {
        throw "当前分支是 '$CurrentBranch'。请先运行：git switch custom/main"
    }

    $StatusLines = @(& git status --porcelain=v1)
    if ($LASTEXITCODE -ne 0) {
        throw '无法读取工作区状态。'
    }

    if ($StatusLines.Count -gt 0) {
        throw '工作区存在未提交改动。请先提交或暂存这些改动，再同步上游。'
    }

    $UpstreamUrl = (& git remote get-url upstream).Trim()
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($UpstreamUrl)) {
        throw '未配置 upstream 远程仓库。请参阅 customization/README.zh-CN.md。'
    }

    Write-Stage -Message "获取上游更新：$UpstreamUrl"
    Invoke-GitCommand -ArgumentList @('fetch', 'upstream', '--prune', '--tags')

    Write-Stage -Message '快进本地 main 到 upstream/main'
    Invoke-GitCommand -ArgumentList @('switch', 'main')
    Invoke-GitCommand -ArgumentList @('merge', '--ff-only', 'upstream/main')

    Write-Stage -Message '将 main 合并到 custom/main'
    Invoke-GitCommand -ArgumentList @('switch', 'custom/main')
    Invoke-GitCommand -ArgumentList @('merge', '--no-edit', 'main')

    if (-not $SkipInstall) {
        Write-Stage -Message '按锁文件重装依赖'
        Invoke-NpmCommand -ArgumentList @('ci', '--cache', $NpmCachePath)
    }

    if (-not $SkipValidation) {
        Write-Stage -Message '运行类型检查'
        Invoke-NpmCommand -ArgumentList @('run', 'typecheck')

        Write-Stage -Message '运行测试'
        Invoke-NpmCommand -ArgumentList @('test')

        Write-Stage -Message '运行生产构建'
        Invoke-NpmCommand -ArgumentList @('run', 'build')
    }

    $HeadSummary = (& git log -1 --oneline).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw '同步完成，但无法读取最新提交。'
    }

    Write-Host "`n同步完成：$HeadSummary" -ForegroundColor Green
}
finally {
    Pop-Location
}

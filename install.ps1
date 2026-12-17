# install.ps1: 将 Gemini-Codex-Bridge 一键还原到当前用户的 %USERPROFILE%\.gemini\ 目录
# 用法:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -DryRun

param(
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$repoRoot   = Split-Path -Parent $MyInvocation.MyCommand.Path
$geminiRoot = Join-Path $env:USERPROFILE '.gemini'

$files = @(
    @{
        Src = Join-Path $repoRoot   'bin\use-gpt.ps1'
        Dst = Join-Path $geminiRoot 'bin\use-gpt.ps1'
    },
    @{
        Src = Join-Path $repoRoot   'skills\ai-team-commander\SKILL.md'
        Dst = Join-Path $geminiRoot 'config\skills\ai-team-commander\SKILL.md'
    },
    @{
        Src = Join-Path $repoRoot   'skills\gpt-prompt-architect\SKILL.md'
        Dst = Join-Path $geminiRoot 'config\skills\gpt-prompt-architect\SKILL.md'
    }
)

foreach ($item in $files) {
    if (-not (Test-Path -LiteralPath $item.Src)) {
        throw "缺少源文件：$($item.Src)"
    }
    $dstDir = Split-Path -Parent $item.Dst
    if ($DryRun) {
        Write-Output "[DryRun] $($item.Src) -> $($item.Dst)"
    } else {
        if (-not (Test-Path -LiteralPath $dstDir)) {
            New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
        }
        Copy-Item -LiteralPath $item.Src -Destination $item.Dst -Force
        Write-Output "已还原：$($item.Dst)"
    }
}

if (-not $DryRun) {
    Write-Output ''
    Write-Output '全部 3 个文件已还原完成。'
    Write-Output '下一步：确认已运行 codex login，然后执行自检：'
    Write-Output '  & "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --check'
}

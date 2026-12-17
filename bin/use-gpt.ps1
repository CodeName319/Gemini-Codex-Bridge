# use-gpt.ps1: 总指挥把活派给 GPT (本地 Codex CLI，Windows PowerShell 版)
#   use-gpt.ps1 <目录> "任务"                     写代码 (默认 gpt-6.3-astra)
#   use-gpt.ps1 --resume <会话ID> <目录> "追加"   接着上次干
#   use-gpt.ps1 --review <目录> ["补充要求"]      终审改动 (默认 gpt-6.2-sol，目录须是 git 仓库)
#   use-gpt.ps1 --image <目录> "画面要求"         出图，存进 <目录>/images
#   use-gpt.ps1 --research <目录> "问题"          上网查资料，结论附来源
#   use-gpt.ps1 --check                           自检

$ErrorActionPreference = 'Stop'

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[Console]::InputEncoding  = $utf8NoBom
[Console]::OutputEncoding = $utf8NoBom
$Global:OutputEncoding    = $utf8NoBom

$codexCmdInfo = Get-Command codex -ErrorAction SilentlyContinue
$CODEX = if ($codexCmdInfo) { $codexCmdInfo.Source } else { $null }

$WORK       = if ($env:GPT_WORK_MODEL)   { $env:GPT_WORK_MODEL }   elseif ($env:SOL_WORK_MODEL)   { $env:SOL_WORK_MODEL }   else { 'gpt-6.3-astra' }
$REVIEW     = if ($env:GPT_REVIEW_MODEL) { $env:GPT_REVIEW_MODEL } elseif ($env:SOL_REVIEW_MODEL) { $env:SOL_REVIEW_MODEL } else { 'gpt-6.2-sol' }
$EFFORT_VAL = if ($env:GPT_EFFORT)       { $env:GPT_EFFORT }       elseif ($env:SOL_EFFORT)       { $env:SOL_EFFORT }       else { 'high' }
$EFFORT     = "model_reasoning_effort=$EFFORT_VAL"

$LOG_DIR = Join-Path $env:USERPROFILE '.use-gpt'
if (-not (Test-Path -LiteralPath $LOG_DIR)) {
    New-Item -ItemType Directory -Path $LOG_DIR -Force | Out-Null
}
$LOG = Join-Path $LOG_DIR (Get-Date -Format 'yyyyMMdd-HHmmss')

$RULES = @'
规则：只做任务写明的，不顺手加功能；接口已定死的不改。
任务里的事实和代码或数据对不上时，先停下来指出。不装依赖、不提交、不推送。
最后用中文交回：改了哪些文件、怎么测的、测试结果。
'@

$REVIEW_ASK = @'
你是终审，只看不改。先用 git status 和 git diff（含未跟踪的新文件）
看清全部改动，必要时跑测试，对照验收标准逐条审查。问题分两级：
【挡上线】= 会算错钱、丢数据、越权、发错消息、让发布出事故，且说得清怎么发生；
其他都是【建议】，不挡上线。中文输出：先写结论（通过 / 不通过），再列两级问题。
'@

function Assert-ArgCount {
    param([int]$Actual, [int]$MinRequired)
    if ($Actual -lt $MinRequired) {
        [Console]::Error.WriteLine('参数不对，用法见脚本开头')
        exit 2
    }
}

function Resolve-CodexRunner {
    if (-not $CODEX) {
        Write-Output '没找到 Codex：请先安装 Codex CLI 并确保 codex 在 PATH 中'
        exit 1
    }
    $ext = [System.IO.Path]::GetExtension($CODEX).ToLowerInvariant()
    if ($ext -eq '.exe') {
        return @{ FileName = $CODEX; PrefixArgs = @() }
    }
    $baseDir = Split-Path -Parent $CODEX
    $entryJs = Join-Path $baseDir 'node_modules\@openai\codex\bin\codex.js'
    if (Test-Path -LiteralPath $entryJs) {
        $localNode = Join-Path $baseDir 'node.exe'
        $nodeExe = if (Test-Path -LiteralPath $localNode) {
            $localNode
        } else {
            (Get-Command node.exe -ErrorAction Stop).Source
        }
        return @{ FileName = $nodeExe; PrefixArgs = @($entryJs) }
    }
    return @{ FileName = 'cmd.exe'; PrefixArgs = @('/c', $CODEX) }
}

function Format-WinArg {
    param([string]$Arg)
    if ($null -eq $Arg -or $Arg.Length -eq 0) { return '""' }
    if ($Arg -notmatch '[\s"]') { return $Arg }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('"')
    $backslashes = 0
    for ($i = 0; $i -lt $Arg.Length; $i++) {
        $ch = $Arg[$i]
        if ($ch -eq '\') {
            $backslashes++
        } elseif ($ch -eq '"') {
            [void]$sb.Append('\', $backslashes * 2 + 1)
            [void]$sb.Append('"')
            $backslashes = 0
        } else {
            if ($backslashes -gt 0) {
                [void]$sb.Append('\', $backslashes)
                $backslashes = 0
            }
            [void]$sb.Append($ch)
        }
    }
    if ($backslashes -gt 0) {
        [void]$sb.Append('\', $backslashes * 2)
    }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function Invoke-CodexProcess {
    param(
        [string[]]$CodexArgs,
        [string]$StdinText = ''
    )
    $runner = Resolve-CodexRunner
    $allArgs = @($runner.PrefixArgs) + @($CodexArgs)
    $argLine = ($allArgs | ForEach-Object { Format-WinArg $_ }) -join ' '

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName               = $runner.FileName
    $psi.Arguments              = $argLine
    $psi.WorkingDirectory       = (Get-Location).Path
    $psi.UseShellExecute        = $false
    $psi.CreateNoWindow         = $true
    $psi.RedirectStandardInput  = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.StandardOutputEncoding = $utf8NoBom
    $psi.StandardErrorEncoding  = $utf8NoBom

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()

    $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
    $stderrTask = $proc.StandardError.ReadToEndAsync()

    if ($StdinText.Length -gt 0) {
        $bytes = $utf8NoBom.GetBytes($StdinText)
        $proc.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
        $proc.StandardInput.BaseStream.Flush()
    }
    $proc.StandardInput.Close()

    $proc.WaitForExit()
    $stdoutText = $stdoutTask.GetAwaiter().GetResult()
    $stderrText = $stderrTask.GetAwaiter().GetResult()
    $exitCode   = $proc.ExitCode
    $proc.Dispose()

    return @{
        ExitCode = $exitCode
        StdOut   = $stdoutText
        StdErr   = $stderrText
    }
}

function Invoke-GptRun {
    param(
        [string]$Name,
        [string[]]$CodexArgs,
        [string]$PromptText
    )
    $out = "$LOG-$Name.md"
    $err = "$LOG-$Name.log"
    $fullArgs = @($CodexArgs) + @('-o', $out, '-')

    $res = Invoke-CodexProcess -CodexArgs $fullArgs -StdinText $PromptText

    $logText = $res.StdErr
    if (-not [string]::IsNullOrWhiteSpace($res.StdOut)) {
        if ($logText.Length -gt 0 -and -not $logText.EndsWith("`n")) { $logText += "`r`n" }
        $logText += $res.StdOut
    }
    [System.IO.File]::WriteAllText($err, $logText, $utf8NoBom)

    $lines = @($logText -split "`r?`n")
    if ($res.ExitCode -ne 0) {
        Write-Output "Codex 运行失败，日志：$err"
        $tailCount = [Math]::Min(20, $lines.Count)
        if ($tailCount -gt 0) {
            $lines[($lines.Count - $tailCount)..($lines.Count - 1)] | ForEach-Object { Write-Output $_ }
        }
        exit 1
    }

    $sessionId = ''
    foreach ($line in $lines) {
        if ($line -match '^session id:\s*(\S+)') {
            $sessionId = $Matches[1]
            break
        }
    }

    Write-Output "会话ID: $sessionId"
    Write-Output "过程日志: $err"
    Write-Output '----- GPT 的汇报 -----'
    if (Test-Path -LiteralPath $out) {
        $resultText = [System.IO.File]::ReadAllText($out, $utf8NoBom).TrimEnd("`r", "`n")
        Write-Output $resultText
    }
}

$argc = $args.Count
$cmd  = if ($argc -ge 1) { [string]$args[0] } else { '' }

switch ($cmd) {
    '--check' {
        $loginRes = Invoke-CodexProcess -CodexArgs @('login', 'status')
        if ($loginRes.ExitCode -ne 0) {
            Write-Output 'Codex 未登录：请先运行 codex login 登录 ChatGPT 账号'
            exit 1
        }
        $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ('use-gpt-check-' + [Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            Invoke-GptRun -Name 'check' -CodexArgs @(
                'exec', '-m', $WORK, '-c', 'model_reasoning_effort=low',
                '-c', 'approval_policy=never', '-s', 'read-only',
                '--skip-git-repo-check', '--ephemeral', '-C', $tmpDir
            ) -PromptText '只回复这一句：GPT 已接通'
        } finally {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    '--resume' {
        Assert-ArgCount -Actual $argc -MinRequired 4
        $sessionId = [string]$args[1]
        $workDir   = [string]$args[2]
        $extra     = [string]$args[3]
        if (-not (Test-Path -LiteralPath $workDir -PathType Container)) {
            [Console]::Error.WriteLine("目录不存在：$workDir")
            exit 1
        }
        Push-Location -LiteralPath $workDir
        try {
            Invoke-GptRun -Name 'resume' -CodexArgs @(
                'exec', 'resume', '-m', $WORK, '-c', $EFFORT,
                '-c', 'approval_policy=never',
                '-c', 'sandbox_mode=workspace-write', $sessionId
            ) -PromptText "$extra`n$RULES"
        } finally {
            Pop-Location
        }
    }

    '--review' {
        Assert-ArgCount -Actual $argc -MinRequired 2
        $workDir = [string]$args[1]
        $extra   = if ($argc -ge 3) { [string]$args[2] } else { '' }
        if (-not (Test-Path -LiteralPath $workDir -PathType Container)) {
            [Console]::Error.WriteLine("目录不存在：$workDir")
            exit 1
        }
        Push-Location -LiteralPath $workDir
        try {
            $prevEAP = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            $null = git rev-parse --is-inside-work-tree 2>&1
            $gitCode = $LASTEXITCODE
            $ErrorActionPreference = $prevEAP
            if ($gitCode -ne 0) {
                Write-Output '不是 git 仓库，先 git init 并提交一次'
                exit 1
            }
            $reviewPrompt = if ($extra) { "$REVIEW_ASK`n$extra" } else { $REVIEW_ASK }
            Invoke-GptRun -Name 'review' -CodexArgs @(
                'exec', '-m', $REVIEW, '-c', $EFFORT,
                '-c', 'approval_policy=never', '-s', 'read-only', '-C', '.'
            ) -PromptText $reviewPrompt
        } finally {
            Pop-Location
        }
    }

    '--image' {
        Assert-ArgCount -Actual $argc -MinRequired 3
        $workDir = [string]$args[1]
        $req     = [string]$args[2]
        $imgDir  = Join-Path $workDir 'images'
        if (-not (Test-Path -LiteralPath $imgDir)) {
            New-Item -ItemType Directory -Path $imgDir -Force | Out-Null
        }
        $imgPrompt = "用图片生成能力出图，每个画面 2 到 3 版，存进 ./images/，文件名用英文。`n中文交回每张图的路径和一句说明。画面要求：$req"
        Invoke-GptRun -Name 'image' -CodexArgs @(
            'exec', '-m', $REVIEW, '-c', 'approval_policy=never',
            '-s', 'workspace-write', '--skip-git-repo-check', '-C', $workDir
        ) -PromptText $imgPrompt
    }

    '--research' {
        Assert-ArgCount -Actual $argc -MinRequired 3
        $workDir  = [string]$args[1]
        $question = [string]$args[2]
        if (-not (Test-Path -LiteralPath $workDir -PathType Container)) {
            [Console]::Error.WriteLine("目录不存在：$workDir")
            exit 1
        }
        $resPrompt = "上网查资料回答问题：多个来源互相核对，结论附网址，查不到就直说。`n中文交回，先写结论。问题：$question"
        Invoke-GptRun -Name 'research' -CodexArgs @(
            '--search', 'exec', '-m', $REVIEW, '-c', 'approval_policy=never',
            '-s', 'workspace-write', '--skip-git-repo-check', '-C', $workDir
        ) -PromptText $resPrompt
    }

    default {
        if ([string]::IsNullOrEmpty($cmd) -or $cmd.StartsWith('-')) {
            Assert-ArgCount -Actual 0 -MinRequired 1
        }
        Assert-ArgCount -Actual $argc -MinRequired 2
        $workDir = $cmd
        $task    = [string]$args[1]
        if (-not (Test-Path -LiteralPath $workDir -PathType Container)) {
            [Console]::Error.WriteLine("目录不存在：$workDir")
            exit 1
        }
        Invoke-GptRun -Name 'work' -CodexArgs @(
            'exec', '-m', $WORK, '-c', $EFFORT,
            '-c', 'approval_policy=never', '-s', 'workspace-write',
            '--skip-git-repo-check', '-C', $workDir
        ) -PromptText "$task`n$RULES"
    }
}

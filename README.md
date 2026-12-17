# Gemini-Codex-bridge（Gemini 总指挥 + 本地 Codex / GPT 执行员）

一套轻量、可迁移的 Windows 跨模型协作配置：由 Gemini（Antigravity）负责理需求、搭框架、写前端与整合交付，通过本地 Codex CLI 调度 GPT 负责后端、算法、数据处理、查资料、出图与终审。

## 目录结构

```text
Gemini-Codex-bridge/
├── bin/
│   └── use-gpt.ps1                          # Windows PowerShell 调度脚本
├── skills/
│   ├── ai-team-commander/SKILL.md           # 总指挥角色与 7 步协作流程
│   └── gpt-prompt-architect/SKILL.md        # 派活前的 GPT 专用提示词编译器
├── install.ps1                              # 一键还原到 %USERPROFILE%\.gemini\
└── README.md
```

## 换机还原步骤（Windows）

1. 安装 Node.js 与 OpenAI Codex CLI，并登录 ChatGPT 账号：
   ```powershell
   codex login
   ```
2. 在本仓库根目录执行一键还原（会自动复制到 `%USERPROFILE%\.gemini\` 对应位置）：
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
   ```
   如需预览将要复制的文件而不实际写入，可加 `-DryRun` 参数。
3. 验证 GPT 连通性：
   ```powershell
   & "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --check
   ```
4. 重启或新开 Antigravity 会话即可自动加载两个全局 Skill。

## 常用命令

```powershell
# 自检
& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --check

# 派活写代码（默认 gpt-6.3-astra）
& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" "D:\path\to\project" "任务说明"

# 续跑上次会话
& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --resume <会话ID> "D:\path\to\project" "追加修改"

# 只读终审（默认 gpt-6.2-sol，项目须是 git 仓库）
& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --review "D:\path\to\project" "验收标准：……"

# 上网查资料
& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --research "D:\path\to\project" "要查的问题"

# 出参考图
& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --image "D:\path\to\project" "画面要求"
```

## 环境变量覆盖（可选）

- `GPT_WORK_MODEL`：写代码/续跑模型（默认 `gpt-6.3-astra`）
- `GPT_REVIEW_MODEL`：终审/查资料/出图模型（默认 `gpt-6.2-sol`）
- `GPT_EFFORT`：推理强度（默认 `high`，免费版或省额度可设为 `medium`）

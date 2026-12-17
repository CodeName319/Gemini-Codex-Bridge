# Gemini-Codex-bridge

让 **Antigravity（Gemini）作为总指挥**，通过本地 **OpenAI Codex CLI** 自动调度 **GPT** 协同开发、代码终审、联网查资料与出图的轻量化 Windows 协作套件。

无需复杂的多 Agent 框架、无需第三方反代网关，仅由 **1 个 PowerShell 调度脚本 + 2 个 Antigravity 全局 Skill** 组成，开箱即用。

---

## 核心理念与角色分工

这套工作流将复杂开发任务拆成「总控」与「执行」两层，发挥两个模型各自的长处：

| 角色 | 承担方 | 负责事项 |
| :--- | :--- | :--- |
| **拍板人** | 你（用户） | 提需求、确认方案拍板、最终验收 |
| **总指挥** | Gemini（Antigravity） | 理清需求、拆分模块、定死接口与验收标准、写文案与前端、复核改动、整合交付 |
| **执行员** | GPT（本地 Codex CLI） | 成块的后端/算法/数据处理/建模、联网查资料、参考图生成、基于 Git Diff 的独立只读终审 |

### 大任务 7 步协作闭环

1. **理需求**：明确一句话目标、必做/延后项与待确认点，不擅自脑补。
2. **参考图（按需）**：涉及 3D、分镜或视觉构图时，先出草图定方向。
3. **搭框架**：拆分模块归属，对派给 GPT 的模块先定死输入/输出/格式与可逐条检查的验收标准。
4. **等你拍板**：方案未确认前不开工。
5. **并行开工**：派活前先经 `gpt-prompt-architect` 编译为无歧义的 GPT 专用提示词，由 `use-gpt.ps1` 调度 Codex 执行；同时 Gemini 处理前端、文案与集成。
6. **独立终审**：用 `use-gpt.ps1 --review` 做只读审查，区分【挡上线】与【建议】，只修阻断上线的问题，最多审 2 轮。
7. **人话交付**：汇总改了什么、怎么测的、还有哪些待人工确认。

> 小改动（几十行以内、微调文案、修复审查问题）由 Gemini 直接完成，不走重流程。

---

## 主要特性

- **Windows 原生零乱码**：`use-gpt.ps1` 直接通过 `.NET Process` 调用底层 `node.exe + codex.js`，以纯 UTF-8 字节流写入 `stdin`，彻底规避 Windows PowerShell 5.1 管道中文变 `???`、`codex exec` 等待标准输入挂起以及命令行参数长度限制。
- **内置提示词编译器**：每次派活自动触发 `gpt-prompt-architect`，对冲 GPT 过度字面化、静默脑补、规则冲突与擅自扩写等问题。
- **会话续跑与过程留痕**：每次执行自动提取 `session id` 并保存过程日志与最终汇报至 `%USERPROFILE%\.use-gpt\`，支持 `--resume` 接续上下文修改。
- **账号与模型灵活适配**：默认适配 ChatGPT Plus（写代码 `gpt-6.3-astra`，终审/查资料 `gpt-6.2-sol`，推理强度 `high`），免费版或自定义模型均可通过环境变量一键切换。

---

## 目录结构

```text
Gemini-Codex-bridge/
├── bin/
│   └── use-gpt.ps1                          # Windows PowerShell 调度脚本
├── skills/
│   ├── ai-team-commander/SKILL.md           # 总指挥角色与 7 步协作流程 Skill
│   └── gpt-prompt-architect/SKILL.md        # 派活前的 GPT 专用提示词编译 Skill
├── install.ps1                              # 一键安装脚本（复制到 %USERPROFILE%\.gemini\）
└── README.md
```

运行 `install.ps1` 后，文件会安装到当前用户的 Antigravity 全局配置目录：

| 仓库路径 | 安装目标路径 |
| :--- | :--- |
| `bin/use-gpt.ps1` | `%USERPROFILE%\.gemini\bin\use-gpt.ps1` |
| `skills/ai-team-commander/SKILL.md` | `%USERPROFILE%\.gemini\config\skills\ai-team-commander\SKILL.md` |
| `skills/gpt-prompt-architect/SKILL.md` | `%USERPROFILE%\.gemini\config\skills\gpt-prompt-architect\SKILL.md` |

---

## 前置条件

- **操作系统**：Windows（支持 PowerShell 5.1 及 PowerShell 7+）
- **主控端**：[Antigravity](https://antigravity.google/)（自动加载 `%USERPROFILE%\.gemini\config\skills\` 下的全局 Skill）
- **执行端**：Node.js 与 OpenAI Codex CLI，并已登录 ChatGPT 账号（或配置 OpenAI API）：
  ```powershell
  npm install -g @openai/codex
  codex login
  ```
- **Git**：使用 `--review` 只读终审功能时，目标项目需为 Git 仓库。

---

## 快速开始

### 1. 克隆仓库

```powershell
git clone https://github.com/CodeName319/Gemini-Codex-bridge.git
cd Gemini-Codex-bridge
```

### 2. 一键安装

先预览将要复制的文件路径（不实际写入）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -DryRun
```

确认无误后执行安装：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

### 3. 连通性自检

```powershell
& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --check
```

成功时会输出类似以下内容：

```text
会话ID: 01a28495-xxxx-xxxx-xxxx-xxxxxxxxxxxx
过程日志: C:\Users\<你的用户名>\.use-gpt\20261217-231817-check.log
----- GPT 的汇报 -----
GPT 已接通
```

### 4. 开始使用

重启或**新开一个 Antigravity 对话**，两个全局 Skill 会自动生效。直接用自然语言对话即可触发：

- **确认 GPT 是否在线**：直接说 `检查一下`
- **开启完整团队开发流**：说 `按团队模式帮我做一个……`
- **让 GPT 做独立代码终审**：说 `让 GPT 帮我终审一下这个项目`
- **单独编译/优化给 GPT 的提示词**：说 `帮我把这段需求写成给 GPT 用的提示词`

---

## `use-gpt.ps1` 命令参考

除了由 Gemini 自动调用外，你也可以在 PowerShell 中手动调用全部 6 种模式：

| 模式 | 命令示例 | 说明 |
| :--- | :--- | :--- |
| **自检** | `& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --check` | 检查 Codex 安装、登录状态与模型连通性 |
| **派活写代码** | `& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" "D:\proj" "实现 XX 接口"` | 使用写代码模型（`workspace-write` 沙盒），自动附加防越界规则 |
| **续跑会话** | `& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --resume <会话ID> "D:\proj" "补齐边界单测"` | 按上次返回的会话 ID 继续修改 |
| **只读终审** | `& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --review "D:\proj" "验收标准：……"` | 在 `read-only` 沙盒中审查 `git status`/`git diff`，输出【挡上线】与【建议】 |
| **联网查资料** | `& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --research "D:\proj" "对比 A 与 B 的最新版本差异"` | 启用 Codex `--search` 联网检索，结论附来源网址 |
| **出参考图** | `& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --image "D:\proj" "赛博朋克风格登录页草图"` | 在项目目录下生成 `./images/` 并返回图片路径与说明 |

> **多行提示词建议**：在 PowerShell 中传递长提示词或包含引号/XML 标签的内容时，推荐使用单引号 here-string 避免转义问题：
> ```powershell
> $prompt = @'
> # Role & Objective
> ...
> '@
> & "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" "D:\proj" $prompt
> ```

---

## 模型与账号配置（环境变量）

无需修改脚本，通过环境变量即可随时覆盖默认模型与推理强度：

| 环境变量 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `GPT_WORK_MODEL` | `gpt-6.3-astra` | 普通派活、续跑与 `--check` 使用的模型 |
| `GPT_REVIEW_MODEL` | `gpt-6.2-sol` | `--review`、`--research`、`--image` 使用的模型 |
| `GPT_EFFORT` | `high` | 推理强度（可选 `low` / `medium` / `high` / `xhigh` 等，视账号模型而定） |

### ChatGPT 免费版 / 省额度推荐配置

如果你的 ChatGPT 免费版账号尚未解锁 `gpt-6.3-astra` 或 `gpt-6.2-sol`，可先切到免费版可用模型并适当降低推理强度：

```powershell
# 当前终端临时生效
$env:GPT_WORK_MODEL   = "gpt-6-luna"
$env:GPT_REVIEW_MODEL = "gpt-6-luna"
$env:GPT_EFFORT       = "medium"

& "$env:USERPROFILE\.gemini\bin\use-gpt.ps1" --check
```

如需永久生效，可直接编辑 `%USERPROFILE%\.gemini\bin\use-gpt.ps1` 顶部的默认值，或在 Windows 系统环境变量中设置上述变量。

---

## 常见问题（FAQ）

### 1. 报错 `model_not_found` / `model_not_in_accessible_catalog`
说明当前 ChatGPT 账号等级暂不支持默认配置的模型。可运行以下命令查看你本机 Codex 账号已解锁的模型列表：

```powershell
node -e "const fs=require('fs'),p=process.env.USERPROFILE+'\\.codex\\models_cache.json';for(const m of JSON.parse(fs.readFileSync(p,'utf8')).models)console.log(m.slug,'|',m.display_name)"
```

挑一个列表中显示的 `slug` 填进 `GPT_WORK_MODEL` / `GPT_REVIEW_MODEL` 即可。

### 2. `--review` 提示“不是 git 仓库，先 git init 并提交一次”
只读终审依赖 `git status` 和 `git diff` 精确识别改动范围。请先在目标项目目录执行：

```powershell
git init
git add .
git commit -m "chore: initial commit"
```

### 3. 日志存在哪里？会泄露隐私吗？
所有运行日志与 GPT 汇报都只保存在你本机的 `%USERPROFILE%\.use-gpt\` 目录下，不会上传到任何第三方，可随时手动清空。本仓库脚本与 Skill 均为纯文本模板，不包含任何账号密码或 API Key。

---

## 卸载方式

删除以下 3 个文件/目录即可完全卸载，不影响你原有的 `GEMINI.md` 或 Codex 配置：

- `%USERPROFILE%\.gemini\bin\use-gpt.ps1`
- `%USERPROFILE%\.gemini\config\skills\ai-team-commander\`
- `%USERPROFILE%\.gemini\config\skills\gpt-prompt-architect\`

# Claude Code 双机同步方案

两台 Mac 之间同步 Claude Code 记忆/配置 + 项目代码，实现无缝切换。

## 架构

```
┌─────────────────────────────────────────────────────────┐
│                    iCloud Drive                          │
│  ClaudeSync/claude/                                      │
│    ├── projects/       (记忆，同步)                       │
│    ├── rules/          (规则，同步)                       │
│    ├── settings.json   (设置，同步)                       │
│    ├── agents/         (agents，同步)                     │
│    ├── sessions.nosync (不同步，各机器独立)                │
│    ├── cache.nosync    (不同步)                           │
│    └── ...                                               │
└─────────────────────────────────────────────────────────┘
         ↑ symlink                    ↑ symlink
    ~/.claude (Mac A)            ~/.claude (Mac B)

项目代码：Git push/pull，不走 iCloud
```

## 核心原则

1. **Claude 记忆/配置** → iCloud 同步（自动，无感）
2. **项目代码** → Git push/pull（手动，安全）
3. **用户名不同** → symlink 桥接（零风险）
4. **不要同时在两台 Mac 上操作**（iCloud 无文件锁）

## 快速开始

### 主机（有工作内容的 Mac）

```bash
# 下载并执行主机脚本
bash setup_primary.sh
```

### 从机（第二台 Mac）

```bash
# 1. 安装 Claude Code
npm install -g @anthropic-ai/claude-code

# 2. 确保 iCloud 下载完成（Finder 中 ClaudeSync 文件夹无云朵图标）

# 3. 执行从机脚本（替换主机用户名）
PRIMARY_USER=woody bash setup_secondary.sh

# 4. 安装 gh CLI 并登录
brew install gh
gh auth login
```

### 日常使用

```
Mac A 上工作
  ↓
工作完成 → git commit + git push
  ↓
等 iCloud 同步（Finder 确认无云朵/进度条）
  ↓
切换到 Mac B
  ↓
git pull → 继续工作（Claude 自动加载最新记忆）
```

## 文件说明

| 文件 | 用途 |
|------|------|
| `setup_primary.sh` | 主机一键配置脚本 |
| `setup_secondary.sh` | 从机一键配置脚本 |
| `sync_guide.md` | 完整方案文档（原理、故障排查等） |

## 同步范围

| 内容 | 方式 | 说明 |
|------|------|------|
| Claude 记忆 (`projects/*/memory/`) | iCloud | 两台共享项目背景 |
| Claude rules/agents | iCloud | 共享规则和自定义agent |
| Claude settings.json | iCloud | 共享模型配置 |
| sessions/cache/debug | `.nosync` 排除 | 各机器独立 |
| history.jsonl | `.nosync` 排除 | 对话历史各机器独立 |
| 项目源代码 | **Git** | push/pull，最安全 |
| node_modules/venv | 不同步 | 各机器本地安装 |

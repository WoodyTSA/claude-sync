# Claude Code 双机同步 — 完整方案文档

## 目标

两台 Mac 之间实现：
1. **Claude Code 记忆同步** — 切换电脑时 Claude 记得所有项目背景
2. **配置同步** — rules、agents、settings 共享
3. **项目代码同步** — 通过 Git push/pull，安全可靠

## 核心架构

```
┌─ iCloud Drive ──────────────────────────┐
│  ClaudeSync/claude/                      │
│    ├── projects/       ✅ 同步           │
│    ├── rules/          ✅ 同步           │
│    ├── agents/         ✅ 同步           │
│    ├── settings.json   ✅ 同步           │
│    ├── sessions.nosync ❌ 不同步         │
│    ├── cache.nosync    ❌ 不同步         │
│    └── debug.nosync    ❌ 不同步         │
└─────────────────────────────────────────┘
         ↑ symlink             ↑ symlink
   ~/.claude (Mac A)     ~/.claude (Mac B)
      用户: woody           用户: supertsa
                                 │
                    symlink 桥接用户名差异：
                    -Users-supertsa → -Users-woody
```

**项目代码不走 iCloud**，用 Git 管理——避免 .git 目录损坏和冲突风险。

---

## 前提条件

- 两台 Mac 使用**同一个 Apple ID**
- 两台 Mac 都开启了 **iCloud Drive**
- 两台 Mac 都安装了 **Claude Code** (`npm install -g @anthropic-ai/claude-code`)
- 两台 Mac 都安装了 **gh CLI** (`brew install gh && gh auth login`)
- 项目代码都有 **GitHub 远程仓库**

用户名**不需要相同**——通过 symlink 桥接解决。

---

## 设置步骤

### 主机（有工作内容的 Mac）

```bash
bash setup_primary.sh
```

脚本执行内容：
1. 创建 iCloud 同步目录 `~/iCloud Drive/ClaudeSync/`
2. 备份当前 `~/.claude/`
3. 移动 `~/.claude/` 到 iCloud，原位留 symlink
4. 用 `.nosync` 后缀排除临时文件（sessions、cache、debug 等）

### 从机（第二台 Mac）

等 iCloud 同步完成后：

```bash
PRIMARY_USER=woody bash setup_secondary.sh
```

脚本执行内容：
1. 将 `~/.claude` 链接到 iCloud 中主机的 claude 目录
2. 创建本机的 `.nosync` 临时目录
3. 创建用户名桥接 symlink（自动扫描主机项目并创建映射）

---

## 日常使用

### 切换电脑

```
Mac A 上工作完毕
  ↓
1. git commit -m "进度描述"
2. git push
3. 等 iCloud 同步完成（Finder 中 ClaudeSync 无云朵/进度条）
  ↓
切换到 Mac B
  ↓
4. cd 项目目录
5. git pull
6. claude     ← 自动加载最新记忆
```

### 在从机上打开新项目

当在从机上首次打开一个主机已有记忆的项目：

```bash
# 如果 Claude 提示找不到记忆，手动创建桥接
cd ~/.claude/projects
ln -s -Users-woody-<project-path> -Users-supertsa-<project-path>
```

或者重新运行从机脚本自动扫描：
```bash
PRIMARY_USER=woody bash setup_secondary.sh
```

### 在从机上 Clone 新项目

```bash
# 用 gh CLI clone
gh repo clone <owner>/<repo>

# 或者 git clone
git clone https://github.com/<owner>/<repo>.git
```

---

## 什么该同步，什么不该

| 内容 | 方式 | 说明 |
|------|------|------|
| Claude 记忆 (`projects/*/memory/`) | iCloud | 核心，两台共享 |
| Claude rules | iCloud | 共享自定义规则 |
| Claude agents | iCloud | 共享自定义 agent |
| Claude settings.json | iCloud | 共享设置 |
| sessions/cache/debug | `.nosync` | 本机临时状态 |
| history.jsonl | `.nosync` | 对话历史各机独立 |
| 项目源代码 | **Git** | push/pull 最安全 |
| node_modules/venv | 不同步 | 各机 `npm install` |
| build/dist/.next | 不同步 | 构建产物本地生成 |

---

## MCP 配置

MCP 配置在 `~/.claude/settings.json` 中，会跟着 iCloud 同步。

**注意**：如果 MCP 引用了本机路径（如 `/opt/homebrew/bin/node`），两台机器的路径需一致。

方案：
- **推荐**：确保两台 Mac 用 Homebrew 安装相同工具，路径自然一致
- **备选**：用 `~/.claude/settings.local.json` 在每台机器上覆盖本机特有的配置（此文件不同步）

---

## 故障排查

### iCloud 同步慢或卡住

```bash
# 重启 iCloud 同步进程
killall bird
# 系统会自动重启
```

### 出现冲突文件

iCloud 冲突文件名带 "2" 或 "(冲突)" 字样：
```bash
find ~/Library/Mobile\ Documents/com~apple~CloudDocs/ClaudeSync/ \
  -name "*冲突*" -o -name "* 2.*" 2>/dev/null
```

### Claude 找不到记忆

```bash
# 确认 symlink
ls -la ~/.claude

# 确认项目目录
ls ~/.claude/projects/

# 如果从机用户名不同，确认桥接 symlink 存在
ls -la ~/.claude/projects/ | grep "^l"
```

### .nosync 目录丢失

从机的 `.nosync` 目录不会从主机同步过来，重新运行从机脚本即可：
```bash
PRIMARY_USER=woody bash setup_secondary.sh
```

### 恢复备份

```bash
ls ~/Library/Mobile\ Documents/com~apple~CloudDocs/ClaudeSync/backups/
# 找到对应时间的备份，复制回来
```

---

## 安全提醒

- **不要同时在两台 Mac 上操作** — iCloud 没有文件锁，同时写会冲突
- **切换前等 iCloud 同步完成** — Finder 中确认无云朵/进度条
- **敏感信息**（API key 等）在 settings.json 中，iCloud 同步后两台机器都能看到，注意保管 Apple ID 安全

---

## 项目 Git 管理规范

### 新项目必须做的事

每个新项目创建时，确保：

1. **添加 `.gitignore`**（推送前必须有，否则大文件会进入历史无法清除）：
   ```gitignore
   node_modules/
   out/
   build/
   dist/
   .next/
   .remotion/
   *.mp4
   *.wav
   *.mp3
   .DS_Store
   .env
   .env.local
   __pycache__/
   .venv/
   venv/
   ```

2. **创建 GitHub 私有仓库并推送**：
   ```bash
   cd 项目目录
   git init
   git add -A
   git commit -m "init: 项目描述"
   gh repo create 项目名 --private --source=. --push
   ```

### 切换电脑前（在当前 Mac 上）

```bash
cd 项目目录
git add -A
git commit -m "wip: 进度描述"
git push
```

### 切换电脑后（在另一台 Mac 上）

**首次 clone：**
```bash
gh repo clone WoodyTSA/项目名
cd 项目名
npm install    # Node 项目
# pip install -r requirements.txt   # Python 项目
```

**后续同步：**
```bash
cd 项目目录
git pull
npm install    # 如果 package.json 有变化
```

### 已有项目仓库

| 项目 | 仓库 | 说明 |
|------|------|------|
| lecture2-remotion | `WoodyTSA/lecture2-remotion` (private) | 动效视频工具 v4.0 |
| claude-sync | `WoodyTSA/claude-sync` (public) | 本同步方案 |

#!/bin/bash
# Claude Code 双机同步 — 从机配置脚本
# 在第二台 Mac 上运行
# 用法: PRIMARY_USER=woody bash setup_secondary.sh
set -e

ICLOUD="$HOME/Library/Mobile Documents/com~apple~CloudDocs"
CLAUDE_SYNC="$ICLOUD/ClaudeSync"
LOCAL_USER=$(whoami)
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# ----------------------------------------
# 0. 前置检查
# ----------------------------------------
echo "=== Claude Code 双机同步 — 从机配置 ==="
echo "本机用户: $LOCAL_USER"
echo ""

if [ -z "$PRIMARY_USER" ]; then
    echo "❌ 请指定主机用户名："
    echo "   PRIMARY_USER=woody bash setup_secondary.sh"
    exit 1
fi

echo "主机用户: $PRIMARY_USER"
echo ""

if [ ! -d "$ICLOUD" ]; then
    echo "❌ iCloud Drive 未启用"
    exit 1
fi

if [ ! -d "$CLAUDE_SYNC/claude" ]; then
    echo "❌ iCloud 中未找到 Claude 配置"
    echo "   请确保：1) 主机已运行 setup_primary.sh  2) iCloud 已同步完成"
    echo ""
    echo "   手动触发下载：打开 Finder → iCloud Drive → ClaudeSync"
    echo "   如果看到云朵图标，双击文件夹触发下载"
    exit 1
fi

# ----------------------------------------
# 1. 备份并链接 ~/.claude
# ----------------------------------------
echo "[1/3] 链接 Claude 配置..."

if [ -d ~/.claude ] && [ ! -L ~/.claude ]; then
    echo "  备份当前 ~/.claude/ ..."
    mkdir -p "$CLAUDE_SYNC/backups"
    cp -r ~/.claude "$CLAUDE_SYNC/backups/secondary_claude_$TIMESTAMP"
    rm -rf ~/.claude
fi

if [ ! -L ~/.claude ]; then
    ln -s "$CLAUDE_SYNC/claude" ~/.claude
    echo "  ✅ ~/.claude -> iCloud"
else
    echo "  ⏭️  ~/.claude 已是 symlink"
fi

# ----------------------------------------
# 2. 初始化 .nosync 目录（不会从主机同步过来）
# ----------------------------------------
echo "[2/3] 初始化本机临时目录..."

CLAUDE_DIR="$CLAUDE_SYNC/claude"

for DIR_NAME in sessions cache debug file-history session-env shell-snapshots paste-cache plans backups; do
    NOSYNC="$CLAUDE_DIR/${DIR_NAME}.nosync"
    LINK="$CLAUDE_DIR/$DIR_NAME"

    # .nosync 目录不会跨机器同步，本机需要自己创建
    if [ ! -d "$NOSYNC" ]; then
        mkdir -p "$NOSYNC"
        echo "  ✅ $DIR_NAME.nosync 已创建"
    fi

    # 确保 symlink 指向 .nosync
    if [ ! -L "$LINK" ]; then
        rm -rf "$LINK"
        ln -s "$NOSYNC" "$LINK"
        echo "  ✅ $DIR_NAME -> .nosync"
    fi
done

# history.jsonl
HISTORY_NOSYNC="$CLAUDE_DIR/history.jsonl.nosync"
HISTORY_LINK="$CLAUDE_DIR/history.jsonl"
if [ ! -f "$HISTORY_NOSYNC" ]; then
    touch "$HISTORY_NOSYNC"
fi
if [ ! -L "$HISTORY_LINK" ]; then
    rm -f "$HISTORY_LINK"
    ln -s "$HISTORY_NOSYNC" "$HISTORY_LINK"
    echo "  ✅ history.jsonl -> .nosync"
fi

# ----------------------------------------
# 3. 用户名桥接（核心）
# ----------------------------------------
echo "[3/3] 创建用户名桥接 symlink..."

PROJECTS_DIR="$CLAUDE_DIR/projects"

if [ "$LOCAL_USER" = "$PRIMARY_USER" ]; then
    echo "  ⏭️  用户名相同，无需桥接"
else
    # 找到主机所有以 -Users-{PRIMARY_USER} 开头的项目目录
    BRIDGED=0
    for PRIMARY_DIR in "$PROJECTS_DIR"/-Users-${PRIMARY_USER}*; do
        if [ -d "$PRIMARY_DIR" ]; then
            DIR_NAME=$(basename "$PRIMARY_DIR")
            # 替换用户名部分
            LOCAL_NAME=$(echo "$DIR_NAME" | sed "s/-Users-${PRIMARY_USER}/-Users-${LOCAL_USER}/")
            LOCAL_PATH="$PROJECTS_DIR/$LOCAL_NAME"

            if [ ! -e "$LOCAL_PATH" ]; then
                ln -s -- "$DIR_NAME" "$LOCAL_PATH"
                echo "  ✅ $LOCAL_NAME -> $DIR_NAME"
                BRIDGED=$((BRIDGED + 1))
            else
                echo "  ⏭️  $LOCAL_NAME 已存在"
            fi
        fi
    done

    if [ $BRIDGED -eq 0 ]; then
        echo "  ⚠️  未找到需要桥接的目录（可能主机还没有项目记忆）"
    else
        echo "  共桥接 $BRIDGED 个项目路径"
    fi
fi

# ----------------------------------------
# 验证
# ----------------------------------------
echo ""
echo "验证..."
if [ -L ~/.claude ] && [ -d ~/.claude/projects ]; then
    echo "  ✅ symlink 正常"
    echo "  ✅ projects 可访问"
    echo ""
    echo "已桥接的项目记忆："
    ls -la "$PROJECTS_DIR" | grep "^l" | head -20
else
    echo "  ❌ 验证失败"
    exit 1
fi

echo ""
echo "========================================="
echo "  ✅ 从机配置完成"
echo "========================================="
echo ""
echo "下一步："
echo "  1. 安装工具: brew install gh && gh auth login"
echo "  2. Clone 项目: gh repo clone <repo-name>"
echo "  3. 启动 Claude Code: claude"
echo ""
echo "注意：当从机上新打开项目时，如果主机还没有该项目的记忆，"
echo "需要在主机生成记忆后，重新运行本脚本补充桥接 symlink。"
echo "或者手动创建："
echo "  cd ~/.claude/projects"
echo "  ln -s -Users-${PRIMARY_USER}-<project> -Users-${LOCAL_USER}-<project>"

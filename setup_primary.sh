#!/bin/bash
# Claude Code 双机同步 — 主机配置脚本
# 在有工作内容的 Mac 上运行
set -e

ICLOUD="$HOME/Library/Mobile Documents/com~apple~CloudDocs"
CLAUDE_SYNC="$ICLOUD/ClaudeSync"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

echo "=== Claude Code 双机同步 — 主机配置 ==="
echo "用户: $(whoami)"
echo ""

# ----------------------------------------
# 0. 前置检查
# ----------------------------------------
if [ ! -d "$ICLOUD" ]; then
    echo "❌ iCloud Drive 未启用或路径不存在"
    echo "   请在 系统设置 → Apple ID → iCloud → iCloud Drive 中开启"
    exit 1
fi

if [ -L ~/.claude ]; then
    echo "⏭️  ~/.claude 已经是 symlink，说明已配置过"
    ls -la ~/.claude
    exit 0
fi

if [ ! -d ~/.claude ]; then
    echo "❌ ~/.claude 不存在，请先安装并运行一次 Claude Code"
    exit 1
fi

# ----------------------------------------
# 1. 创建 iCloud 同步目录
# ----------------------------------------
echo "[1/4] 创建 iCloud 同步目录..."
mkdir -p "$CLAUDE_SYNC/backups"

# ----------------------------------------
# 2. 备份并移动 ~/.claude 到 iCloud
# ----------------------------------------
echo "[2/4] 备份 ~/.claude/ ..."
cp -r ~/.claude "$CLAUDE_SYNC/backups/claude_full_$TIMESTAMP"
echo "  备份位置: $CLAUDE_SYNC/backups/claude_full_$TIMESTAMP"

echo "  移动到 iCloud..."
mv ~/.claude "$CLAUDE_SYNC/claude"
ln -s "$CLAUDE_SYNC/claude" ~/.claude
echo "  ✅ ~/.claude -> iCloud"

# ----------------------------------------
# 3. .nosync 排除临时文件
# ----------------------------------------
echo "[3/4] 排除临时文件..."

CLAUDE_DIR="$CLAUDE_SYNC/claude"

for DIR_NAME in sessions cache debug file-history session-env shell-snapshots paste-cache plans backups; do
    TARGET="$CLAUDE_DIR/$DIR_NAME"
    NOSYNC="$CLAUDE_DIR/${DIR_NAME}.nosync"

    if [ -d "$TARGET" ] && [ ! -L "$TARGET" ]; then
        mv "$TARGET" "$NOSYNC"
        ln -s "$NOSYNC" "$TARGET"
        echo "  ✅ $DIR_NAME -> .nosync"
    elif [ ! -d "$TARGET" ] && [ ! -L "$TARGET" ]; then
        mkdir -p "$NOSYNC"
        ln -s "$NOSYNC" "$TARGET"
        echo "  ✅ $DIR_NAME -> .nosync (新建)"
    else
        echo "  ⏭️  $DIR_NAME 已处理"
    fi
done

# history.jsonl
if [ -f "$CLAUDE_DIR/history.jsonl" ] && [ ! -L "$CLAUDE_DIR/history.jsonl" ]; then
    mv "$CLAUDE_DIR/history.jsonl" "$CLAUDE_DIR/history.jsonl.nosync"
    ln -s "$CLAUDE_DIR/history.jsonl.nosync" "$CLAUDE_DIR/history.jsonl"
    echo "  ✅ history.jsonl -> .nosync"
fi

# ----------------------------------------
# 4. 验证
# ----------------------------------------
echo ""
echo "[4/4] 验证..."
if [ -L ~/.claude ] && [ -d ~/.claude/projects ]; then
    echo "  ✅ symlink 正常"
    echo "  ✅ projects 目录可访问"
else
    echo "  ❌ 验证失败，请检查"
    exit 1
fi

echo ""
echo "========================================="
echo "  ✅ 主机配置完成"
echo "========================================="
echo ""
echo "当前用户名: $(whoami)"
echo "iCloud 路径: $CLAUDE_SYNC/claude"
echo ""
echo "下一步：在从机上运行 setup_secondary.sh"
echo "  PRIMARY_USER=$(whoami) bash setup_secondary.sh"

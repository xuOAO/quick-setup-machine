#!/bin/bash
set -e

########################################
# 说明
# - 将 Zsh 配置持久化到 /data00/wangxu
# - 通过 ZDOTDIR 让 zsh 读取自定义位置的 .zshrc
# - 安装 Oh My Zsh + 常用插件，并写入必要初始化
########################################

USER_DIR="/data00/wangxu"
ZDOTDIR="$USER_DIR/.zsh_config"
ZSH_DIR="$ZDOTDIR/.oh-my-zsh"
ZSHRC_FILE="$ZDOTDIR/.zshrc"
BIN_DIR="$USER_DIR/bin"
FNM_VERSION="24.3.0"

export ZDOTDIR
export ZSH="$ZSH_DIR"

log() {
    echo "$@"
}

ensure_file() {
    local file="$1"
    if [ ! -f "$file" ]; then
        : > "$file"
    fi
}

append_line_if_missing() {
    local file="$1"
    local exact_line="$2"
    ensure_file "$file"
    if ! grep -Fxq "$exact_line" "$file"; then
        echo "$exact_line" >> "$file"
    fi
}

ensure_zshrc_base() {
    if [ ! -f "$ZSHRC_FILE" ]; then
        log "📝 未发现 $ZSHRC_FILE，创建基础 .zshrc..."
        cat > "$ZSHRC_FILE" <<EOF
export ZSH="$ZSH_DIR"
ZSH_THEME="robbyrussell"
plugins=(git)
source "\$ZSH/oh-my-zsh.sh"
EOF
    fi
}

install_packages() {
    log "📦 检查并安装 zsh, git, curl..."
    apt-get update
    apt-get install -y zsh git curl
}

install_oh_my_zsh() {
    if [ -d "$ZSH_DIR" ]; then
        log "✅ Oh My Zsh 已存在，跳过安装: $ZSH_DIR"
        return
    fi

    log "⬇️ 安装 Oh My Zsh 到: $ZSH_DIR"
    curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh | bash -s -- --unattended
}

ensure_ohmyzsh_loaded() {
    # 兼容旧版本脚本留下的简陋 .zshrc：确保至少会 source oh-my-zsh.sh
    if grep -q "oh-my-zsh.sh" "$ZSHRC_FILE"; then
        log "✅ .zshrc 已加载 Oh My Zsh，跳过补全。"
        return
    fi

    log "📝 补全 .zshrc：加载 Oh My Zsh..."
    cat >> "$ZSHRC_FILE" <<EOF

# Oh My Zsh
export ZSH="$ZSH_DIR"
ZSH_THEME="robbyrussell"
source "\$ZSH/oh-my-zsh.sh"
EOF
}

install_plugin_if_missing() {
    local name="$1"
    local repo="$2"
    local dir="$ZSH_DIR/custom/plugins/$name"

    mkdir -p "$ZSH_DIR/custom/plugins"
    if [ -d "$dir" ]; then
        log "✅ 插件已存在，跳过下载: $name"
        return
    fi

    log "⬇️ 下载插件: $name"
    git clone "$repo" "$dir"
}

ensure_plugins_enabled() {
    local desired='plugins=(git zsh-autosuggestions zsh-syntax-highlighting)'

    if grep -q "zsh-autosuggestions" "$ZSHRC_FILE"; then
        log "✅ 插件已在 .zshrc 中启用，跳过修改。"
        return
    fi

    log "📝 修改 .zshrc，启用自动补全和高亮插件..."
    if grep -q '^plugins=' "$ZSHRC_FILE"; then
        sed -i 's/^plugins=(.*/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/' "$ZSHRC_FILE"
    else
        echo "$desired" >> "$ZSHRC_FILE"
    fi
}

ensure_bash_autostart_zsh() {
    local bashrc="$HOME/.bashrc"
    ensure_file "$bashrc"

    if grep -q "ZDOTDIR=$ZDOTDIR" "$bashrc"; then
        log "✅ 已配置 bash 登录自动进入 zsh，跳过写入。"
        return
    fi

    log "🔗 配置 bash 登录自动进入 zsh..."
    cat >> "$bashrc" <<EOF

# Auto-launch Zsh with custom config path
export ZDOTDIR=$ZDOTDIR
[ -x "\$(command -v zsh)" ] && exec zsh
EOF
}

ensure_cli_path() {
    mkdir -p "$BIN_DIR"
    append_line_if_missing "$ZSHRC_FILE" "export PATH=\"$BIN_DIR:\$PATH\""

    if [ -f "$BIN_DIR/coco" ]; then
        log "✅ coco 已存在于持久化目录: $BIN_DIR/coco"
    else
        log "❌ 持久化目录中不存在 coco，需要手动安装到: $BIN_DIR/coco"
    fi
}

ensure_fnm_init() {
    if [ ! -f "$BIN_DIR/fnm" ]; then
        log "❌ 持久化目录中不存在 fnm，跳过: $BIN_DIR/fnm"
        return
    fi

    log "📝 写入 fnm 初始化配置..."
    append_line_if_missing "$ZSHRC_FILE" 'eval "$(fnm env --use-on-cd)"'
    append_line_if_missing "$ZSHRC_FILE" "fnm default $FNM_VERSION"
    append_line_if_missing "$ZSHRC_FILE" "fnm use $FNM_VERSION"
}

load_fnm_in_current_shell() {
    # 在当前 bash 进程里加载 fnm，使 npm/node 可用
    if [ ! -x "$BIN_DIR/fnm" ]; then
        return 1
    fi
    export PATH="$BIN_DIR:$PATH"
    eval "$("$BIN_DIR/fnm" env --shell bash)" 2>/dev/null || true
    "$BIN_DIR/fnm" use "$FNM_VERSION" >/dev/null 2>&1 || true
    command -v npm >/dev/null 2>&1
}

install_claude_code() {
    if command -v claude >/dev/null 2>&1; then
        log "✅ Claude Code 已安装，跳过: $(command -v claude)"
        return
    fi

    if ! command -v npm >/dev/null 2>&1; then
        load_fnm_in_current_shell || {
            log "❌ 未找到 npm（fnm 未就绪），跳过 Claude Code 安装"
            return
        }
    fi

    log "📦 通过 npm 安装 Claude Code（使用 npmmirror 源）..."
    npm install -g @anthropic-ai/claude-code --registry=https://registry.npmmirror.com
}

install_uv() {
    if [ -x "$BIN_DIR/uv" ]; then
        log "✅ uv 已存在，跳过下载: $BIN_DIR/uv"
        return
    fi

    log "⬇️ 下载安装 uv 到: $BIN_DIR"
    mkdir -p "$BIN_DIR"
    curl -LsSf https://astral.sh/uv/install.sh | \
        env UV_INSTALL_DIR="$BIN_DIR" UV_UNMANAGED_INSTALL="$BIN_DIR" INSTALLER_NO_MODIFY_PATH=1 sh
}

ensure_scripts_autoload() {
    local scripts_dir="/data00/wangxu/scripts"
    log "📝 写入 proxy.sh / cc_api.sh 自动加载配置..."
    append_line_if_missing "$ZSHRC_FILE" "# 自动加载持久化脚本"
    append_line_if_missing "$ZSHRC_FILE" "[ -f \"$scripts_dir/proxy.sh\" ] && source \"$scripts_dir/proxy.sh\""
    append_line_if_missing "$ZSHRC_FILE" "[ -f \"$scripts_dir/cc_api.sh\" ] && source \"$scripts_dir/cc_api.sh\""
}

main() {
    log "🚀 开始配置 Zsh 及其插件..."
    log "📍 ZDOTDIR=$ZDOTDIR"
    install_packages
    mkdir -p "$ZDOTDIR"

    ensure_zshrc_base
    install_oh_my_zsh
    ensure_ohmyzsh_loaded

    install_plugin_if_missing "zsh-autosuggestions" "https://github.com/zsh-users/zsh-autosuggestions"
    install_plugin_if_missing "zsh-syntax-highlighting" "https://github.com/zsh-users/zsh-syntax-highlighting.git"
    ensure_plugins_enabled

    ensure_bash_autostart_zsh

    log "🛠️ 开始配置持久化 CLI 工具..."
    ensure_cli_path
    ensure_fnm_init

    log "📦 安装 Claude Code 与 uv..."
    install_claude_code
    install_uv

    log "🔗 配置 proxy.sh / cc_api.sh 开机自动加载..."
    ensure_scripts_autoload

    log "🔧 配置 GCC 10 编译器（PyTorch JIT 编译需要 GCC >= 9）..."
    append_line_if_missing "$ZSHRC_FILE" "export CC=/data00/gcc-10/bin/gcc"
    append_line_if_missing "$ZSHRC_FILE" "export CXX=/data00/gcc-10/bin/g++"
    append_line_if_missing "$ZSHRC_FILE" "export LD_LIBRARY_PATH=/data00/gcc-10/lib64:\$LD_LIBRARY_PATH"
    export CC=/data00/gcc-10/bin/gcc
    export CXX=/data00/gcc-10/bin/g++
    export LD_LIBRARY_PATH=/data00/gcc-10/lib64:$LD_LIBRARY_PATH

    log "🔧 配置 NVIDIA 性能分析工具 PATH..."
    append_line_if_missing "$ZSHRC_FILE" "export PATH=/data00/nvidia/nsight-compute/2025.2.1:\$PATH"
    append_line_if_missing "$ZSHRC_FILE" "export PATH=/data00/nvidia/nsight-systems/2025.1.3/bin:\$PATH"
    export PATH=/data00/nvidia/nsight-compute/2025.2.1:$PATH
    export PATH=/data00/nvidia/nsight-systems/2025.1.3/bin:$PATH

    log "🎉 全部配置完成！"
    log "👉 请在当前终端手动执行: 🌟exec zsh  (或者退出容器重新进入) 即可生效！"
}

main "$@"

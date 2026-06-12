#!/bin/bash
set -e

########################################
# 说明
# - 将 Zsh 配置持久化到指定目录（默认 /data00/wangxu）
# - 通过 ZDOTDIR 让 zsh 读取自定义位置的 .zshrc
# - 安装 Oh My Zsh + 常用插件，并写入必要初始化
#
# 用法:
#   ./setup.sh                     # 交互式，每个功能模块都会询问
#   ./setup.sh --prefix /mnt/data  # 自定义安装目录
#   ./setup.sh -y                  # 全部 yes，跳过所有交互
#   ./setup.sh --prefix /mnt/data -y
########################################

USER_DIR="/data00/wangxu"
ASSUME_YES=0

usage() {
    cat <<EOF
用法: $0 [--prefix <dir>] [-y]

选项:
  -p, --prefix <dir>   持久化根目录 (默认: /data00/wangxu)
  -y, --yes            对所有交互式询问回答 yes（全自动模式）
  -h, --help           显示此帮助信息
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        -p|--prefix)
            if [ -z "${2:-}" ]; then
                echo "错误: $1 需要一个参数" >&2
                usage >&2
                exit 1
            fi
            USER_DIR="$2"
            shift 2
            ;;
        --prefix=*)
            USER_DIR="${1#*=}"
            shift
            ;;
        -y|--yes)
            ASSUME_YES=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "错误: 未知参数 $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

# 规整为绝对路径（去掉末尾的 /）
USER_DIR="${USER_DIR%/}"
case "$USER_DIR" in
    /*) ;;
    *)
        echo "错误: --prefix 必须是绝对路径，收到: $USER_DIR" >&2
        exit 1
        ;;
esac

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

# 交互式确认。-y 模式直接返回 yes。
# 用法: confirm "提示语" 或 confirm "提示语" "n"  (第二参数为默认值, 默认 y)
confirm() {
    local prompt="$1"
    local default="${2:-y}"
    local hint reply

    if [ "$ASSUME_YES" = "1" ]; then
        log "👉 $prompt [auto-yes]"
        return 0
    fi

    if [ "$default" = "y" ]; then
        hint="[Y/n]"
    else
        hint="[y/N]"
    fi

    # 优先从 /dev/tty 读取（避免 stdin 被管道占用时无法交互）；
    # 都不可用时使用默认值，并提示用户改用 -y 或重定向 stdin。
    # 注意: [ -r /dev/tty ] 在某些容器里返回 true 但实际无法 open，
    # 因此用一次实际 open (exec 3</dev/tty) 来探测。
    if (exec 3</dev/tty) 2>/dev/null; then
        read -r -p "👉 $prompt $hint " reply </dev/tty
    elif [ -t 0 ]; then
        read -r -p "👉 $prompt $hint " reply
    else
        log "⚠️  无可用 tty，使用默认值 ($default)。如需自动确认请加 -y。"
        reply="$default"
    fi

    reply="${reply:-$default}"
    case "$reply" in
        y|Y|yes|YES|Yes) return 0 ;;
        *) return 1 ;;
    esac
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
    log "📍 USER_DIR=$USER_DIR"
    log "📍 ZDOTDIR=$ZDOTDIR"
    if [ "$ASSUME_YES" = "1" ]; then
        log "⚙️  非交互模式 (-y): 所有步骤自动确认"
    fi

    # ---- 1. Zsh + Oh My Zsh + 插件 ----
    if confirm "[1/5] 安装/配置 Zsh + Oh My Zsh + 插件? (写入 $ZSHRC_FILE, 插件位于 $ZSH_DIR/custom/plugins, 并让 bash 登录自动进入 zsh)"; then
        install_packages
        mkdir -p "$ZDOTDIR"

        ensure_zshrc_base
        install_oh_my_zsh
        ensure_ohmyzsh_loaded

        install_plugin_if_missing "zsh-autosuggestions" "https://github.com/zsh-users/zsh-autosuggestions"
        install_plugin_if_missing "zsh-syntax-highlighting" "https://github.com/zsh-users/zsh-syntax-highlighting.git"
        ensure_plugins_enabled

        ensure_bash_autostart_zsh
    else
        log "⏭️  跳过 Zsh 配置"
    fi

    # ---- 2. CLI 工具: PATH/fnm + Claude Code + uv ----
    if confirm "[2/5] 配置持久化 CLI 工具 (PATH=$BIN_DIR, fnm node $FNM_VERSION, Claude Code, uv 安装到 $BIN_DIR)?"; then
        log "🛠️  开始配置持久化 CLI 工具..."
        ensure_cli_path
        ensure_fnm_init

        log "📦 安装 Claude Code 与 uv..."
        install_claude_code
        install_uv
    else
        log "⏭️  跳过 CLI 工具配置"
    fi

    # ---- 3. 业务脚本自动加载 ----
    if confirm "[3/5] 配置 proxy.sh / cc_api.sh 开机自动加载? (在 $ZSHRC_FILE 中 source /data00/wangxu/scripts/{proxy.sh,cc_api.sh})"; then
        log "🔗 配置 proxy.sh / cc_api.sh 开机自动加载..."
        ensure_scripts_autoload
    else
        log "⏭️  跳过业务脚本自动加载"
    fi

    # ---- 4. GCC 10 ----
    if confirm "[4/5] 配置 GCC 10 编译器环境变量? (写入 $ZSHRC_FILE: CC/CXX=/data00/gcc-10/bin/{gcc,g++}, LD_LIBRARY_PATH 追加 /data00/gcc-10/lib64)"; then
        log "🔧 配置 GCC 10 编译器（PyTorch JIT 编译需要 GCC >= 9）..."
        append_line_if_missing "$ZSHRC_FILE" "export CC=/data00/gcc-10/bin/gcc"
        append_line_if_missing "$ZSHRC_FILE" "export CXX=/data00/gcc-10/bin/g++"
        append_line_if_missing "$ZSHRC_FILE" "export LD_LIBRARY_PATH=/data00/gcc-10/lib64:\$LD_LIBRARY_PATH"
        export CC=/data00/gcc-10/bin/gcc
        export CXX=/data00/gcc-10/bin/g++
        export LD_LIBRARY_PATH=/data00/gcc-10/lib64:$LD_LIBRARY_PATH
    else
        log "⏭️  跳过 GCC 10 配置"
    fi

    # ---- 5. NVIDIA Nsight ----
    if confirm "[5/5] 配置 NVIDIA Nsight 路径? (写入 $ZSHRC_FILE: PATH 追加 /data00/nvidia/nsight-compute/2025.2.1 与 /data00/nvidia/nsight-systems/2025.1.3/bin)"; then
        log "🔧 配置 NVIDIA 性能分析工具 PATH..."
        append_line_if_missing "$ZSHRC_FILE" "export PATH=/data00/nvidia/nsight-compute/2025.2.1:\$PATH"
        append_line_if_missing "$ZSHRC_FILE" "export PATH=/data00/nvidia/nsight-systems/2025.1.3/bin:\$PATH"
        export PATH=/data00/nvidia/nsight-compute/2025.2.1:$PATH
        export PATH=/data00/nvidia/nsight-systems/2025.1.3/bin:$PATH
    else
        log "⏭️  跳过 NVIDIA Nsight 配置"
    fi

    log "🎉 全部配置完成！"
    log "👉 请在当前终端手动执行: 🌟exec zsh  (或者退出容器重新进入) 即可生效！"
}

main "$@"

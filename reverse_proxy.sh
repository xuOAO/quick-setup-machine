# proxy.sh - 快捷开关代理

PROXY_URL="http://127.0.0.1:7890"

proxy() {
    case "$1" in
        on)
            export http_proxy="$PROXY_URL"
            export https_proxy="$PROXY_URL"
            echo "✅ 代理已开启: $PROXY_URL"
            ;;
        off)
            unset http_proxy
            unset https_proxy
            echo "❌ 代理已关闭"
            ;;
        status)
            if [[ -n "$http_proxy" ]]; then
                echo "🌐 当前代理: $http_proxy"
            else
                echo "🔌 代理未开启"
            fi
            ;;
        *)
            echo "用法: proxy {on|off|status}"
            ;;
    esac
}

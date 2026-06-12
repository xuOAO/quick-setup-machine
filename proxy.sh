# proxy.sh - 快捷开关代理

PROXY_URL="http://sys-proxy-rd-relay.byted.org:8118"
NO_PROXY_DOMAINS="byted.org,localhost"

proxy() {
    case "$1" in
        on)
            export http_proxy="$PROXY_URL"
            export https_proxy="$PROXY_URL"
            export no_proxy="$NO_PROXY_DOMAINS"
            echo "✅ 代理已开启: $PROXY_URL"
            ;;
        off)
            unset http_proxy
            unset https_proxy
            unset no_proxy
            echo "❌ 代理已关闭"
            ;;
        status)
            if [[ -n "$http_proxy" ]]; then
                echo "🌐 当前代理: $http_proxy"
                echo "🚫 no_proxy: ${no_proxy:-未设置}"
            else
                echo "🔌 代理未开启"
            fi
            ;;
        *)
            echo "用法: proxy {on|off|status}"
            ;;
    esac
}

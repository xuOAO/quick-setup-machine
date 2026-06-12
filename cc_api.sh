# Managed — paimon owns auth, tracing, and model routing.
# Set every model variant so Claude Code's internal tasks (planning,
# background, subagent) all route through paimon. Skipping a variant
# falls back to bare Anthropic and fails on egress WAF.
# MODEL="modelhub/gpt-5.5"
MODEL="modelhub/orange_o47"
export ANTHROPIC_BASE_URL="https://paimon.byted.org"
export ANTHROPIC_AUTH_TOKEN="paimon_26L5EMon5m7hZvBigjansLfBMxjBSG22"
export ANTHROPIC_MODEL="${MODEL}"
export ANTHROPIC_DEFAULT_OPUS_MODEL="${MODEL}"
export ANTHROPIC_DEFAULT_SONNET_MODEL="${MODEL}"
export ANTHROPIC_DEFAULT_HAIKU_MODEL="${MODEL}"
export CLAUDE_CODE_SUBAGENT_MODEL="${MODEL}"

#!/usr/bin/env bash
set -euo pipefail

nft add table inet lab_fw
nft add chain inet lab_fw input '{ type filter hook input priority 0; policy accept; }'
nft flush chain inet lab_fw input

nft add rule inet lab_fw input tcp dport 8080 counter drop
nft add rule inet lab_fw input udp dport 53 counter drop

echo "[!] Applied broken nftables policy (dropping TCP/8080 and UDP/53):"
nft list ruleset

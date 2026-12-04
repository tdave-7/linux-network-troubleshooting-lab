#!/usr/bin/env bash
set -euo pipefail

nft flush chain inet lab_fw input

nft add rule inet lab_fw input iif lo accept
nft add rule inet lab_fw input ct state established,related accept

nft add rule inet lab_fw input tcp dport 8080 counter accept
nft add rule inet lab_fw input udp dport 53 counter accept

echo "[+] Applied healthy stateful nftables policy:"
nft list ruleset
EOF

sed -i 's/\r$//' scripts/firewall-break.sh scripts/firewall-fix.sh
chmod +x scripts/firewall-break.sh scripts/firewall-fix.sh

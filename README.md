# Foundational Linux Networking & Traffic Analysis Lab

A hands-on CLI network troubleshooting lab demonstrating root cause analysis (RCA) across **OSI Layers 3–7** using `nftables`, `tcpdump`, `ss`, `dig`, Linux network namespaces (`ip netns`), and **Wireshark**.

---

## Architecture & Topology

```text
+-----------------------------------+          +-----------------------------------+
|            client-node            |          |            server-node            |
|          (172.28.0.10/24)         |          |          (172.28.0.20/24)         |
|                                   |          |                                   |
|  Tools: curl, dig, ping, tcpdump  | =======> |  Services: HTTP (:8080), DNS (:53)|
|                                   |  Bridge  |  Firewall: nftables (inet filter) |
+-----------------------------------+          +-----------------------------------+
```

### Repository Structure
* `docker-compose.yml` — Two-node Ubuntu 24.04 lab topology (`172.28.0.0/24` custom bridge network).
* `scripts/firewall-break.sh` — `nftables` ingress rules simulating silent packet drops on `TCP/8080` and `UDP/53`.
* `scripts/firewall-fix.sh` — Stateful `nftables` recovery policy (`ct state established,related`) restoring service access.
* `pcaps/` — Raw packet captures (`01-tcp-drop.pcap`, `02-tcp-reject.pcap`, `03-dns-drop.pcap`).
* `screenshots/` — Terminal diagnostics and Wireshark packet dissection captures.

---

## Quickstart (Reproduce This Lab)

```bash
git clone [https://github.com/tdave-7/linux-network-troubleshooting-lab.git](https://github.com/tdave-7/linux-network-troubleshooting-lab.git)
cd linux-network-troubleshooting-lab
docker compose up -d
```

---

## 1. Healthy Baseline Verification

Before injecting faults, I verified Layer 3 interface addressing (`ip -br addr`), Layer 4 listening sockets (`ss -tulnp`), and healthy HTTP (`:8080`) and DNS (`:53`) responses across the bridge network:

* **Server-side checks (`server-node`):** Confirmed `eth0` was assigned `172.28.0.20/24` and both `python3` (`TCP/8080`) and `dnsmasq` (`UDP/53`) were actively listening.
* **Client-side checks (`client-node`):** Confirmed `dig @172.28.0.20 internal.corp.local` resolved to `172.28.0.20` and `curl -I http://172.28.0.20:8080` returned `HTTP/1.0 200 OK`.

### Server Baseline (`ip -br addr` & `ss -tulnp`)
![Server Baseline](screenshots/01-server-baseline.png)

### Client Baseline (`dig` & `curl`)
![Client Baseline](screenshots/client-receives.png)

---

## 2. Case Study A: Silent Packet Loss (`DROP`) vs. Active Refusal (`REJECT`)

* **Symptom:** `curl http://172.28.0.20:8080` stalled until timeout even though Layer 3 ICMP `ping` succeeded.
* **Diagnostic Workflow:**
  1. Verified Layer 3 reachability (`ping 172.28.0.20`) and Layer 4 socket state (`ss -tulnp`).
  2. Inspected `nft list table inet lab_fw` and observed incrementing drop counters on `tcp dport 8080`.
  3. Captured raw wire traffic via `tcpdump -i eth0 -nn -U -w /tmp/01-tcp-drop.pcap tcp port 8080` and compared `drop` against `reject with tcp reset`.

| Firewall Behavior | `nftables` Verdict | Client Error | Wireshark Signature |
| :--- | :--- | :--- | :--- |
| **Silent Drop** | `drop` | `Connection timed out` | Repeated `[TCP Retransmission] [SYN]` frames, zero reply |
| **Active Reject** | `reject with tcp reset` | `Connection refused` | Single `[SYN]` followed in ~1.4 ms by `[RST, ACK]` |

### Kernel Firewall Drop Counter (`nftables`)
![nftables Drop Counter](screenshots/nftables-drop-counter.png)

### Wireshark Analysis: Silent Drop ([`pcaps/01-tcp-drop.pcap`](pcaps/01-tcp-drop.pcap))
![Wireshark SYN Retransmissions](screenshots/image_fde5ab.png)

### Wireshark Analysis: Active Reset ([`pcaps/02-tcp-reject.pcap`](pcaps/02-tcp-reject.pcap))
![Wireshark TCP Reset](screenshots/image_fd7223.png)

---

## 3. Case Study B: Isolating DNS Resolution Failures (Layer 7 / UDP 53)

* **Symptom:** Name resolution for `internal.corp.local` timed out while direct IP ICMP `ping` succeeded with `0%` packet loss.
* **Root Cause & Fix:** `nftables` dropped inbound `udp dport 53` packets ([`pcaps/03-dns-drop.pcap`](pcaps/03-dns-drop.pcap)). Applying [`scripts/firewall-fix.sh`](scripts/firewall-fix.sh) restored stateful `ct state established,related` tracking and explicitly permitted `udp dport 53` and `tcp dport 8080`.

###

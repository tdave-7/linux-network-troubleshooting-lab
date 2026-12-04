# Foundational Linux Networking & Traffic Analysis Lab

A hands-on CLI network troubleshooting lab demonstrating root cause analysis (RCA) across OSI Layers 3–7 using `nftables`, `tcpdump`, `ss`, `dig`, Linux network namespaces (`ip netns`), and Wireshark.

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
Quickstart (Reproduce This Lab)Bashgit clone [https://github.com/tdave-7/linux-network-troubleshooting-lab.git](https://github.com/tdave-7/linux-network-troubleshooting-lab.git)
cd linux-network-troubleshooting-lab
docker compose up -d
1. Healthy Baseline VerificationBefore injecting faults, I verified Layer 3 interface addressing (ip -br addr), Layer 4 listening sockets (ss -tulnp), and healthy HTTP (:8080) and DNS (:53) responses across the bridge network.Server-side checks (server-node): Confirmed eth0 was assigned 172.28.0.20/24 and both python3 (TCP/8080) and dnsmasq (UDP/53) were listening.Client-side checks (client-node): Confirmed dig @172.28.0.20 internal.corp.local resolved to 172.28.0.20 and curl -I http://172.28.0.20:8080 returned HTTP/1.0 200 OK.2. Case Study A: Silent Packet Loss (DROP) vs. Active Refusal (REJECT)Symptom: curl http://172.28.0.20:8080 stalled until timeout even though ICMP ping succeeds.Diagnostic Workflow:Verified Layer 3 reachability (ping 172.28.0.20) and Layer 4 socket state (ss -tulnp).Inspected nft list table inet lab_fw and observed incrementing drop counters on tcp dport 8080.Captured raw wire traffic via tcpdump -i eth0 -nn -U -w /tmp/01-tcp-drop.pcap tcp port 8080 and compared drop against reject with tcp reset.Behaviornftables VerdictClient ErrorWireshark SignatureSilent DropdropConnection timed outRepeated [TCP Retransmission] [SYN] frames, zero replyActive Rejectreject with tcp resetConnection refusedSingle [SYN] followed in ~1.4 ms by [RST, ACK]Kernel Firewall Drop Counter (nftables)Wireshark Capture: Silent Drop (pcaps/01-tcp-drop.pcap)Wireshark Capture: Active Reset (pcaps/02-tcp-reject.pcap)3. Case Study B: Isolating DNS Resolution Failures (Layer 7 / UDP 53)Symptom: Name resolution for internal.corp.local timed out while direct IP ICMP ping succeeds with 0% packet loss.Root Cause & Fix: nftables dropped inbound udp dport 53 packets (pcaps/03-dns-drop.pcap). Applying scripts/firewall-fix.sh restored stateful ct state established,related tracking and explicitly permitted udp dport 53 and tcp dport 8080.4. Container Network Isolation Under the Hood (ip netns)To demonstrate how Linux isolates network stacks without Docker abstractions, I provisioned an isolated network namespace (isolated-app) linked to the host namespace via a veth virtual Ethernet pair (10.99.0.1/24 <-> 10.99.0.2/24).Baship netns add isolated-app
ip link add veth-host type veth peer name veth-ns
ip link set veth-ns netns isolated-app
ip addr add 10.99.0.1/24 dev veth-host && ip link set veth-host up
ip netns exec isolated-app ip addr add 10.99.0.2/24 dev veth-ns
ip netns exec isolated-app ip link set lo up && ip netns exec isolated-app ip link set veth-ns up
ip netns exec isolated-app ping -c 2 10.99.0.1

3. Save and exit `nano`: press **`Ctrl + O`**, **`Enter`**, then **`Ctrl + X`**.

*Verification:* Run `tail -n 10 README.md` in Git Bash to confirm the file now 

# Network security audit — active network scanning (2026-12-25)

Area: network (active scanner). Scanner host: meridian (192.168.1.5 on wlp1s0, 100.93.234.2 on tailscale0; also pangolin tunnel 100.90.128.5/24).
Authorized per scope.md: full TCP scans (`-p-`, all 65535 ports), `-T4`, `--host-timeout`, SYN scans (`-sS`) via `sudo -n`. No UDP, no exploit scripts, no brute force.
Tools: nmap 7.993, arp-scan 1.10.0 (ephemeral nix store paths; nothing installed). Remote vantage scans run ephemerally via SSH on zenith/andromeda with /tmp output cleaned up afterwards (verified).
Raw outputs: `reports/raw/network/` (LAN scans in `reports/raw/network/lan/`).

## Status: COMPLETE — all planned scans done; no background processes left running.

## Scan inventory (all artifacts under reports/raw/network/)

| # | Target | Type | Result | Raw file |
|---|---|---|---|---|
| 1 | meridian 100.93.234.2 (self via tailscale0) | full -p- -sS | done (89s) — limited semantics (NET-06) | nmap-tailscale-meridian.{xml,txt} |
| 2 | aether 100.98.127.33 | full -p- -sS | done (15s) — 13 open | nmap-tailscale-aether.{xml,txt} |
| 3 | andromeda 100.109.225.26 | full -p- -sS | done (14s) — 11 open | nmap-tailscale-andromeda.{xml,txt} |
| 4 | zenith 100.109.203.141 | full -p- -sS | done (13s) — 4 open | nmap-tailscale-zenith.{xml,txt} |
| 5 | homeassistant 100.108.26.57 | full -p- -sS | done (893s; retransmission-cap warning) — 14 open | nmap-tailscale-homeassistant.{xml,txt} |
| 6 | aether public 138.199.154.23 (IPv4, from meridian) | full -p- -sS | done (22s) — 6 open | nmap-aether-public.{xml,txt} |
| 7 | aether IPv6 2a01:4f8:c17:3c6f::1, **from andromeda** (meridian has no IPv6 route) | -6 -sS --top-ports 1000 | done (5s) — 5 open | nmap-aether-public-ipv6-from-andromeda.{xml,txt} |
| 8 | meridian 100.93.234.2, **from zenith** (peer vantage = true tailnet view) | full -p- -sS | done (11s) — 3 open | nmap-tailscale-meridian-from-zenith.{xml,txt} |
| 9 | LAN 192.168.1.0/24 discovery | arp-scan --localnet | done — 15 devices | arp-scan-lan.txt |
| 10 | LAN per-device full -p- scans (16 targets incl. meridian .5; .7 via -Pn) | -sS -T4 --host-timeout 20m | all done; 3 hit host-timeout → top-ports-1000 fallback per mission | lan/nmap-lan-*.{xml,txt} |
| 11 | -sV second pass (--version-intensity 3) on every open port found | -sV | done (fleet, homeassistant, 11 LAN devices) | sv-*.{xml,txt}, lan/sv-lan-*.{xml,txt} |
| 12 | Ground truth: listening sockets + firewall ruleset | ss -tlnp (local+SSH), iptables-nft -S (meridian) | done | ss-*.txt, iptables-meridian-*.txt |
| 13 | Snapshots | tailscale status, ip -br addr | done | tailscale-status.txt, meridian-addrs.txt |

Not scanned (offline/unreachable per scope.md + observed): voyager (192.168.1.120, offline 360d), hyperion, hyperion-1, david, pixel-10a, samsung-s21 (tailnet-offline), callisto (not on tailnet/LAN), andromeda LAN IP 192.168.1.139 (no route from meridian's LAN — andromeda is on a different site: public tailnet endpoint 90.184.179.246, different global IPv6 prefix 2a05:f6c4:111b::/64; assessed via tailnet only), LAN .25 (ASKEY box stopped answering ARP mid-audit — no port data obtainable), LAN .73 (unresponsive even to -Pn; private-MAC device likely asleep).

## Tailnet scan results (full 65535 TCP) + declared-config cross-check

### aether 100.98.127.33 — 13 open (65522 closed-RST)
| Port | -sV | Ground truth (ss on aether) | Declared? |
|---|---|---|---|
| 22 | OpenSSH 10.6 | sshd 0.0.0.0:22 | yes (openssh) |
| 25/465/587/993 | Stalwart smtp/smtps/submission/imaps | stalwart *:25/*:465/*:587/*:993 | yes — hosts/aether/mailserver.nix allowedTCPPorts |
| 80/443 | Golang net/http(+TLS) | no host listener — container DNAT (pangolin/gerbil, hosts/aether/containers/pangolin/default.nix) | container config (intended public entrypoint) |
| 4848 | HTTP 302 → /account (Stalwart admin/web UI) | stalwart 0.0.0.0:4848 | declared ONLY for interface podman1 (mailserver.nix:218) — reachable on tailnet due to NET-01 |
| 8080 | nginx | nginx 0.0.0.0:8080 | declared ONLY for podman1 (netbird.nix:120) — reachable on tailnet due to NET-01 |
| 8081 | Golang net/http | netbird-server *:8081 | netbird.nix declares backend `127.0.0.1:8081` — **runtime binds *:8081 (config drift, NET-02)**; not in allowedTCPPorts |
| 9090 | Golang net/http | netbird-server *:9090 | netbird.nix metricsPort 9090; not in allowedTCPPorts — reachable via NET-01 |
| 33073 | grpc | netbird-server *:33073 (management gRPC) | not in allowedTCPPorts — reachable via NET-01 |
| 45883 | Golang net/http | .tailscaled-wra bound to 100.98.127.33%tailscale0 | Tailscale PeerAPI socket (tailscaled runtime, not a declared service) |

### andromeda 100.109.225.26 — 11 open (65524 closed-RST)
| Port | -sV | Ground truth | Declared? |
|---|---|---|---|
| 22 | OpenSSH 10.6 | sshd | yes |
| 80/443 | Golang net/http(+TLS) | DNAT — traefik container | containers/traefik.nix |
| 4848 | appserv-http? | DNAT — **searxng container** (containers/searxng.nix:16 `host = 4848`) | container config; tailnet-wide via NET-01 |
| 5355 | llmnr? | systemd-resolve 0.0.0.0:5355 | **not declared** — NET-03 |
| 6443 | Golang net/http (TLS) | k3s-server *:6443 (k8s API) | yes — k8s/node.nix; tailnet-wide via NET-01 (NET-04) |
| 8501 | Golang net/http | .ncps-wrapped *:8501 (ncps cache; ncps.nix documents `nix copy --to http://andromeda:8501/upload`) | intended |
| 10250 | Golang net/http (TLS) | k3s-server *:10250 (kubelet API) | yes — k8s/node.nix; tailnet-wide via NET-01 (NET-04) |
| 30366/31691 | Golang net/http | k3s NodePorts (DNAT 30000-32767) | cluster services |
| 47798 | Golang net/http | .tailscaled-wra on tailscale0 | Tailscale PeerAPI socket |

Declared but NOT open: 8123/8081 (hosts/andromeda/home-assistant.nix — imported at default.nix:29 but references **enp3s0** while andromeda's NIC is **enp4s0**; no HA services run there; file mirrors hosts/voyager/home-assistant.nix — NET-11), 30089 (configuration.nix:90, no listener), 2379/2380 (etcd not listening on single-node k3s).

### zenith 100.109.203.141 — 4 open (65531 closed-RST)
22 (OpenSSH 10.6, declared) · 5355 (llmnr, systemd-resolve 0.0.0.0:5355, **not declared** — NET-03) · 8080 (llama-server bound to 100.109.203.141 = llama-cpp-router, declared hosts/zenith/services/default.nix with openFirewallInterface=tailscale0) · 61561 (tailscaled PeerAPI socket). Declared but not open: 8081 (configuration.nix:51, no listener — NET-05).

### meridian 100.93.234.2
- Self-scan via tailscale0: 22 + 5355 open, 65533 filtered — **limited semantics** (lo path; misses tailscaled's SO_BINDTODEVICE socket) — NET-06.
- **Peer scan from zenith (authoritative): 22, 5355, 40635 open; 65532 closed-RST.** 40635 = tailscaled PeerAPI (`ss`: `.tailscaled-wra 100.93.234.2%tailscale0:40635`). Closed-RST (not filtered) + ruleset line `-A nixos-fw -i tailscale0 -j nixos-fw-accept` confirm tailscale0 trusted on meridian → NET-01 fleet-wide.
- meridian LAN firewall ground truth (iptables-nft `nixos-fw` chain, iptables-meridian-nixos-fw.txt): `-i tailscale0 -j accept` (all ports!), `-i lo -j accept`, then only 22/tcp, 5353/tcp+udp, 8081/tcp, 41641/udp, 51821/udp, icmp-echo accepted; nb-mgrlab rules (5353/udp, 22054/udp) reference a **nonexistent interface** (NET-13); everything else → nixos-fw-log-refuse. Self-scan of LAN IP showed only 22 open (top-1000) — self-scan caveat applies; ruleset is ground truth.

### homeassistant 100.108.26.57 — 14 open (64794 closed-RST, 727 filtered; retransmission-cap warning → small risk of missed ports)
111/rpcbind · 1880/http nginx · 4357/Golang http · 5355/llmnr · 6054/x11? · 8095+8097+8123+8927/**aiohttp 3.14.5 (Python 3.14)** (8123 = HA web UI) · 18555/39831/54978 unknown · 39301/Golang http · 42957 (closed at -sV time). **Not defined in inventory/data/hosts.nix; SSH port 22 refused → no authenticated review possible** (NET-12).

## Aether — three views compared (tailnet vs public IPv4 vs public IPv6)

| Port | IPv4 public 138.199.154.23 (from meridian) | IPv6 public 2a01:4f8:c17:3c6f::1 (from andromeda, top-1000) | Tailnet 100.98.127.33 |
|---|---|---|---|
| 22 ssh | OPEN | OPEN | OPEN |
| 25 smtp | OPEN | OPEN | OPEN |
| 80 http | OPEN | **filtered** | OPEN |
| 443 https | OPEN | **filtered** | OPEN |
| 465 smtps | **filtered** | **OPEN** | OPEN |
| 587 submission | OPEN | OPEN | OPEN |
| 993 imaps | OPEN | OPEN | OPEN |
| 4848 stalwart admin | filtered | n/a (not in top-1000) | **OPEN** |
| 8080 nginx | filtered | filtered | **OPEN** |
| 8081/9090/33073 netbird | filtered | filtered | **OPEN** |
| 45883 tailscaled PeerAPI | filtered | n/a | OPEN |

- IPv4 public: 56171 filtered (admin-prohibited) + 9358 (no-response) — upstream filter (Hetzner cloud firewall pattern) exposes only 22/25/80/443/587/993.
- IPv6 public: 995/1000 filtered; open 22/25/465/587/993 — **80/443 not on IPv6** (web entrypoint IPv4-only), **465 on IPv6 but not IPv4** → inconsistent public posture (NET-07).
- Tailnet bypasses the upstream filter entirely (WireGuard decapsulates locally) and, due to trusted tailscale0 (NET-01), reaches every listening service.

## LAN device inventory (192.168.1.0/24, arp-scan + full -p- per device + -sV)

| IP | MAC / vendor | Identification (-sV/hostname) | Open TCP ports | hosts.nix? |
|---|---|---|---|---|
| .1 | 74:33:36:13:d4:78 (unknown) | AW3142616000101 — ISP fiber box, meridian's gateway; dnsmasq 2.90, **UPnP (BRCM400) on 5431**, **CWMP/TR-069 on 7547**, admin UI 80/443 | 53, 80, 443, 5431, 7547 | no |
| .2 | 8c:3b:ad:2d:11:a4 NETGEAR | R7800 running **OpenWrt** (uhttpd admin 80/443/8443), **dnsmasq 2.78 (old)**, 631/ipp?, 7787/20005/56688 unidentified | 53, 80, 443, 631, 7787, 8443, 20005, 56688 | no |
| .5 | 14:5a:fc:09:9d:4f | meridian (self) — full scan hit host-timeout (self-scan pathology); top-1000 fallback: 22 open only; ruleset ground truth above | 22 (self-scan caveat) | yes |
| .6 | 10:b5:88:47:c7:c4 Apple | Jannies-iPad.local (iOS: tcpwrapped/unknown) | 49152, 53640, 62078, 64116 | no |
| .7 | 24:b7:2a:67:70:5b "China Dragon Technology" | **Android-2.local — Philips Android TV** (UPnP/DLNA "Philips Intel UPnP SDK 1.4" on 49153, Cast ports 8008/8009/8443, ssl services 1926/6466/6467, 9080, 45169/50727/56789/56790) — needed -Pn (no ping response) | 1925, 1926, 6466, 6467, 8008, 8009, 8443, 9080, 45169, 49153, 50727, 56789, 56790 | no |
| .9 | 30:be:29:5b:8b:fd (unknown) | ssl service on 9668, unidentified | 9668 | no |
| .10 | f0:5c:77:20:a4:93 Google | Chromecast/Google-Home (Cast port pattern, ssl on 8009/8443/9000/10001/10101) | 8008, 8009, 8012, 8443, 9000, 10001, 10101 | no |
| .12 | 84:d6:c5:1d:57:01 SolarEdge | PV inverter — **no open TCP ports** (65534 filtered, fully stealthy) | none | no |
| .13 | 20:1f:3b:74:fb:06 Google | Chromecast/Google-Home + extra ports | 8008, 8009, 8012, 8443, 9000, 10001, 10005, 10007, 10101, 11101 | no |
| .15 | 58:48:49:a0:bb:e6 Waoo | **Android.local** (Android TV box; Cast ports) — full scan hit host-timeout → top-1000 fallback | 8008, 8009, 8443 (top-1000) | no |
| .21 | 38:1b:9e:2e:f2:ac (unknown) | no open TCP ports (65504 closed, 31 filtered) | none | no |
| .22 | 10:62:e5:7f:03:88 Hewlett Packard | **HP ENVY 4520 printer** (web admin 80/443/631/8080, IPP 631, **JetDirect 9100**, **HP Generic Scan Gateway 9220**, 3910/3911, 53048) | 80, 443, 631, 3910, 3911, 8080, 9100, 9220, 53048 | no |
| .23 | ea:d1:30:7e:bc:a7 (locally adm.) | Apple device, private MAC (iOS tcpwrapped) | 49152, 62078, 62742, 64225 | no |
| .25 | 80:78:71:a2:70:bb ASKEY | ISP TV box — stopped answering ARP mid-audit; full scan hit host-timeout with no data; top-1000 (incl. -Pn) → 0 hosts up | no data obtainable | no |
| .27 | 68:55:d4:14:85:c4 (unknown) | IPP-like device (80/443/631 all tcpwrapped) | 80, 443, 631 | no |
| .73 | 3a:6c:d1:f7:63:eb (locally adm.) | unresponsive at scan time (even -Pn; ARP fails — likely asleep phone) | none observed | no |

Tailnet devices not in inventory/data/hosts.nix either: homeassistant, hyperion-1, david, pixel-10a, samsung-s21 (tailscale-status.txt).

## Findings

### NET-01 — HIGH — tailscale0 is a trusted interface fleet-wide: declared firewall ports are bypassed on the tailnet
- Scope: fleet — aether, andromeda, meridian, zenith, hyperion import `self.nixosModules.tailscale` (hosts/*/default.nix: aether:17, andromeda:19, hyperion:11, meridian:14, zenith:19).
- Evidence: `dendritic-modules/services/tailscale.nix` sets `networking.firewall.trustedInterfaces = [ "tailscale0" ]`. Runtime: meridian ruleset `-A nixos-fw -i tailscale0 -j nixos-fw-accept` (iptables-meridian-nixos-fw.txt); tailnet full scans show every listening socket reachable and non-listening ports return RST "closed" instead of firewall "filtered" on aether/andromeda/zenith/meridian-peer-scan. Raw: nmap-tailscale-aether.txt, nmap-tailscale-meridian-from-zenith.txt, iptables-meridian-nixos-fw.txt, ss-aether.txt.
- Impact: any tailnet member (any enrolled device incl. phones) can reach ALL wildcard-bound services on every fleet host — Stalwart admin (4848), netbird management gRPC (33073) + 8081/9090 on aether, kubelet (10250) + k3s API (6443) + NodePorts + searxng (4848) + ncps (8501) on andromeda, llama-cpp-router (8080) on zenith, LLMNR (5355) everywhere. Declared `allowedTCPPorts` give a false sense of restriction on the tailnet.
- Recommendation: remove `trustedInterfaces = [ "tailscale0" ]` from dendritic-modules/services/tailscale.nix; declare per-host `networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ... ]` with only needed ports (verify option name before applying); re-audit tailnet-reachable services afterwards.
- Status: open

### NET-02 — HIGH — aether admin/management services reachable from the entire tailnet (+ config drift on netbird backend bind)
- Scope: aether
- Evidence: tailnet scan + -sV: 4848 = Stalwart admin (HTTP 302 → /account, binds 0.0.0.0), 33073 = netbird management gRPC, 8081/9090 = netbird-server (bind *), 8080 = nginx; all filtered on both public IPs. Config drift: dendritic-modules/services/netbird.nix declares netbird backend `listenAddress = "127.0.0.1:8081"` but runtime `ss` shows netbird-server on `*:8081`. Raw: sv-tailscale-aether.txt, nmap-aether-public.txt, nmap-aether-public-ipv6-from-andromeda.txt, ss-aether.txt, netbird.nix.
- Recommendation: as NET-01; fix the netbird backend bind to 127.0.0.1 as declared (or firewall it); bind Stalwart admin (4848) to localhost/dedicated interface or behind the pangolin tunnel with auth. Verify option names before applying.
- Status: open

### NET-03 — LOW — LLMNR (systemd-resolved TCP/5355) listening on 0.0.0.0 on four hosts; reachable via the trusted tailnet
- Scope: meridian, andromeda, zenith, homeassistant (aether does not run it)
- Evidence: tailnet scans show 5355/tcp open `syn-ack ttl 1` (LLMNR responders set TTL 1 per RFC 4795) on all four; `ss` shows `systemd-resolve 0.0.0.0:5355` on the three NixOS hosts. Nuance: on meridian's LAN, 5355 is NOT in the nixos-fw ruleset (firewalled) — exposure is via the trusted tailscale0 (NET-01) and on homeassistant (firewall unknown). Raw: nmap-tailscale-*.txt, ss-*.txt, sv-tailscale-homeassistant.txt, iptables-meridian-nixos-fw.txt.
- Impact: link-local multicast name resolution reachable by any tailnet peer — hostname spoofing / info leakage on the overlay.
- Recommendation: `services.resolved.llmnr = "false"` where not needed (verify option name before applying).
- Status: open

### NET-04 — MEDIUM — andromeda Kubernetes control-plane services reachable from the whole tailnet
- Scope: andromeda
- Evidence: tailnet scan: 6443 (k3s API), 10250 (kubelet API), NodePorts 30366/31691 open on 100.109.225.26; declared as global allowedTCPPorts in dendritic-modules/k8s/node.nix, but NET-01 makes them reachable from every tailnet member. Raw: nmap-tailscale-andromeda.txt, sv-tailscale-andromeda.txt, ss-andromeda.txt.
- Recommendation: scope 6443/10250 to the interfaces that need them (`networking.firewall.interfaces.<if>.allowedTCPPorts`), restrict kubelet bind address, review k3s TLS SANs (kubectl on meridian uses https://andromeda:6443 — check whether that resolves via tailnet or LAN). Verify option names before applying.
- Status: open

### NET-05 — INFO — declared firewall hole 8081/tcp on meridian and zenith with no listener
- Scope: meridian, zenith
- Evidence: hosts/meridian/configuration.nix:54, hosts/zenith/configuration.nix:51 set `networking.firewall.allowedTCPPorts = [ 8081 ]`; `ss` shows no listener on 8081 on either; scans confirm not open (meridian ruleset does accept 8081 — hole without service). Raw: ss-meridian.txt, ss-zenith.txt, iptables-meridian-nixos-fw.txt.
- Recommendation: remove the stale port or document its purpose. Verify option name before applying.
- Status: open

### NET-06 — INFO — self-scan of a host via its own IP does not represent the peer view (validated; peer scan done)
- Scope: meridian
- Evidence: self-scan of 100.93.234.2 from meridian reported "localhost-response", showed 65533 filtered and missed tailscaled's socket (40635); peer scan from zenith shows 22/5355/40635 open + 65532 closed-RST. Same caveat applies to the LAN self-scan of 192.168.1.5 (hit host-timeout; lo is fully accepted in the ruleset). Raw: nmap-tailscale-meridian.txt vs nmap-tailscale-meridian-from-zenith.txt, iptables-meridian-nixos-fw.txt.
- Recommendation: always assess a host's exposure from a peer vantage point; use the local ruleset (iptables-nft -S) as ground truth for the host itself.
- Status: closed (validated; peer scan + ruleset captured)

### NET-07 — MEDIUM — aether public posture inconsistent between IPv4 and IPv6 (465 IPv6-only; 80/443 IPv4-only)
- Scope: aether
- Evidence: IPv4 public scan: 465 filtered, 80/443 open. IPv6 public scan (from andromeda): 465 OPEN, 80/443 filtered. Stalwart listens *:465 and 465 is in declared allowedTCPPorts. Raw: nmap-aether-public.txt, nmap-aether-public-ipv6-from-andromeda.txt, nmap-tailscale-aether.txt, ss-aether.txt.
- Impact: SMTPS reachable over IPv6 but not IPv4 (upstream filter mismatch); v6-only clients cannot reach the web entrypoint (80/443). Inconsistent exposure between stacks.
- Recommendation: decide the intended public port set per stack; align host firewall + upstream (Hetzner) firewall + service bindings; document intent. Verify option names before applying.
- Status: open

### NET-08 — INFO — device inventory gaps: 15 LAN devices + 5 tailnet devices not tracked in inventory/data/hosts.nix
- Scope: LAN 192.168.1.0/24 + tailnet
- Evidence: arp-scan found 15 LAN devices (ISP box, Netgear R7800/OpenWrt, 2 Apple devices, 2 Google Cast devices, Philips Android TV, SolarEdge inverter, HP printer, ASKEY/Waoo boxes, several unknown/locally-administered MACs); tailnet status shows homeassistant, hyperion-1, david, pixel-10a, samsung-s21 — none defined in inventory/data/hosts.nix. Raw: arp-scan-lan.txt, tailscale-status.txt, lan/nmap-lan-*.txt.
- Recommendation: extend the inventory (or a separate device list) with LAN/tailnet devices incl. MAC vendor and open ports, so future audits can detect new/unknown devices (e.g. unknown vendors at .1/.9/.21/.27 and the "China Dragon Technology" MAC at .7).
- Status: open

### NET-09 — LOW — ISP fiber box (192.168.1.1) exposes UPnP (5431), CWMP/TR-069 (7547) and admin UI (80/443) on the LAN
- Scope: LAN gateway 192.168.1.1 (AW3142616000101)
- Evidence: full scan + -sV: 53/dnsmasq 2.90, 80/443, **5431 = UPnP 1.0 (BRCM400)**, **7547 = CWMP**. Raw: lan/nmap-lan-192-168-1-1.txt, lan/sv-lan-192-168-1-1.txt.
- Impact: UPnP on the gateway lets any LAN device (incl. compromised IoT) request port forwards; CWMP is ISP remote management.
- Recommendation: disable UPnP on the gateway if not needed; verify CWMP is ISP-managed/WAN-only; segment IoT onto a guest VLAN. (ISP-managed box — may not be configurable.)
- Status: open

### NET-10 — LOW — Netgear R7800 (192.168.1.2) runs OpenWrt with old dnsmasq 2.78 and unidentified services
- Scope: LAN 192.168.1.2
- Evidence: -sV: 53 = **dnsmasq 2.78** (2017-era; current OpenWrt ships 2.80+), 80/443/8443 = uhttpd admin, 631 = ipp?, 7787/20005/56688 unidentified. Raw: lan/nmap-lan-192-168-1-2.txt, lan/sv-lan-192-168-1-2.txt.
- Recommendation: update OpenWrt/dnsmasq; identify and disable unused services (631, 7787, 20005, 56688); restrict the admin UI to a management VLAN.
- Status: open

### NET-11 — LOW — andromeda imports a stale home-assistant.nix (wrong NIC enp3s0, unused firewall holes, NAT enabled)
- Scope: andromeda (repo config)
- Evidence: hosts/andromeda/default.nix:29 imports ./home-assistant.nix, which sets allowedTCPPorts [8123, 8081], allowedUDPPorts [5353], `networking.nat.enable = true` with `externalInterface = "enp3s0"` — but andromeda's NIC is **enp4s0** and no process listens on 8123/8081 (tailnet scan + ss). The file is nearly identical to hosts/voyager/home-assistant.nix (voyager is the actual HA/OTBR host). Raw: nmap-tailscale-andromeda.txt, ss-andromeda.txt; repo files hosts/andromeda/home-assistant.nix, hosts/voyager/home-assistant.nix.
- Impact: dead firewall holes + NAT config pointing at a nonexistent interface; repo/runtime config drift.
- Recommendation: remove the import from hosts/andromeda/default.nix (or fix it to match reality); keep HA config only on voyager. Verify option names before applying.
- Status: open

### NET-12 — MEDIUM — homeassistant appliance exposes rpcbind (111) and multiple unidentified services on the tailnet; not in inventory, not SSH-auditable
- Scope: homeassistant (100.108.26.57)
- Evidence: full tailnet scan + -sV: 111/rpcbind open, 1880/nginx, 4357/Go http, 6054/x11?, 8095+8097+8927/aiohttp 3.14.5, 18555/39301/39831/54978 unidentified, 8123 = HA UI (aiohttp). Device absent from inventory/data/hosts.nix; SSH port 22 refused (per scope.md). Raw: nmap-tailscale-homeassistant.txt, sv-tailscale-homeassistant.txt, tailscale-status.txt.
- Impact: rpcbind allows RPC service enumeration from any tailnet member; multiple unidentified services expand attack surface on an unauditable device.
- Recommendation: identify the services via console access; firewall the appliance's tailnet interface to only needed ports (8123 etc.); add the device to inventory/data/hosts.nix. Verify option names before applying.
- Status: open

### NET-13 — LOW — meridian runs a declared Netbird client (second overlay network) whose peer login has expired — service active but no interface
- Scope: meridian
- Evidence: hosts/meridian/default.nix:15 imports `self.nixosModules.netbird-client` (client `mgrlab`, dendritic-modules/services/netbird.nix:11); `systemctl` shows netbird-mgrlab.service active/running, but `ip link` has **no nb-mgrlab interface** and journalctl shows `ERRO ... peer login has expired, please log in once more` (since 2026-12-21, client v0.85.1). Firewall rules for `-i nb-mgrlab` (5353/udp, 22054/udp) are therefore inert. Raw: iptables-meridian-nixos-fw.txt; journalctl -u netbird-mgrlab; repo files above.
- Impact: a second mesh VPN (Netbird, management via aether) is declared on meridian alongside Tailscale but is non-functional (expired login) — either an unnoticed broken control or drift; inert firewall rules mask intent.
- Recommendation: either re-authenticate the netbird peer (and then audit the nb-mgrlab overlay exposure — it was NOT scanned because no interface exists) or remove the netbird-client module from meridian if unintended. Verify option names before applying.
- Status: open

### NET-14 — LOW — LAN printers/IoT expose rich service stacks to the whole LAN (JetDirect, IPP, scan gateway, UPnP/DLNA, Cast)
- Scope: LAN 192.168.1.0/24
- Evidence: .22 = HP ENVY 4520 printer with 80/443/631(IPP)/8080 web admin, **9100 JetDirect**, **9220 HP Generic Scan Gateway**, 3910/3911; .27 = IPP-like device (80/443/631 tcpwrapped); .7 = Philips Android TV with **UPnP/DLNA (49153, "Philips Intel UPnP SDK 1.4")** + Cast ports 8008/8009/8443; .10/.13/.15 = Google Cast devices (8008/8009/8443/9000/10001...). Raw: lan/nmap-lan-192-168-1-22.txt, lan/sv-lan-192-168-1-22.txt, lan/sv-lan-192-168-1-7.txt, lan/nmap-lan-192-168-1-27.txt.
- Impact: any LAN device (or compromised IoT) can print, access the printer's scan gateway/web admin, and interact with TV/Cast devices; JetDirect 9100 has no authentication.
- Recommendation: put printers/IoT/TVs on a segmented VLAN with firewall rules (allow only printing/CAST from user VLANs); disable UPnP on the TV; set a printer admin password. Verify option names before applying.
- Status: open

## Limitations

- TCP only; no UDP scans (per scope.md) — UDP services (WireGuard 41641/51821, mDNS 5353/udp, flannel 8472, netbird 3478, UPnP 1900/udp, CWMP) not assessed.
- Offline hosts not scanned: voyager, hyperion, hyperion-1, david, pixel-10a, samsung-s21, callisto.
- andromeda's LAN IP 192.168.1.139 unreachable from meridian's LAN (different site) — assessed via tailnet only.
- meridian has no global IPv6 route; aether IPv6 assessed from andromeda with **top-1000 ports only** (not full 65535).
- homeassistant full scan hit nmap's retransmission cap on some ports (727 filtered + cap-hit) — small risk of missed open ports on that host.
- LAN full scans of .5 (meridian self), .15 hit the 20m --host-timeout → per mission, **--top-ports 1000 fallback** was run for them (results in lan/*-top1000.txt); .25 produced no data (device stopped answering ARP mid-audit); .73 unresponsive even to -Pn; .7 required -Pn (no ping response) but then completed a full scan.
- Self-scans of meridian (tailnet + LAN IP) have lo-path semantics caveats (NET-06); authoritative views: peer scan from zenith + local iptables ruleset.
- No authenticated scanning; service identification via -sV banners only. homeassistant not SSH-accessible (port 22 refused).
- meridian's pangolin tunnel networks (100.90.128.0/24, 100.96.128.0/24 via pangolin) and the (nonexistent) netbird nb-mgrlab overlay were not scanned — outside the mission target list / no interface exists.
- LAN device .25 (ASKEY) and .73: no port data obtainable (unresponsive at scan time).

## Not run

- UDP scans — out of scope per scope.md (TCP only authorized).
- Full 65535 IPv6 scan of aether — meridian has no IPv6 route ("Network is unreachable"); substituted with top-1000 IPv6 scan from andromeda (done). Full IPv6 -p- not run.
- Scans of offline/unreachable hosts: voyager (192.168.1.120), hyperion, hyperion-1, david, pixel-10a, samsung-s21, callisto — offline per tailscale status / not present on LAN.
- Scan of andromeda 192.168.1.139 from meridian — no route to host (different site).
- Port scan of LAN .25 (ASKEY) — device stopped answering ARP mid-audit; full scan hit host-timeout with no data; top-1000 and -Pn top-1000 both returned 0 hosts up.
- Port scan of LAN .73 — unresponsive even to -Pn (ARP failure).
- Authenticated review of homeassistant — SSH port 22 refused (per scope.md).
- nft CLI on meridian — not installed (`nft: command not found`); used iptables-nft (`/run/current-system/sw/bin/iptables -S`) instead.
- arp-scan fallback `nmap -sn 192.168.1.0/24` — not needed (arp-scan worked).
- chkrootkit / rkhunter — removed from nixpkgs (known gap per scope.md rule 4); not attempted (host-audit tooling, outside this network area).
- Netbird overlay (nb-mgrlab) scan on meridian — no interface exists (peer login expired, NET-13).
- Pangolin tunnel networks (100.90.128.0/24, 100.96.128.0/24) — outside mission target list.

## Process hygiene

All 31 background processes started during this audit have completed (0 running at finish; verified via process list). Remote /tmp artifacts on zenith and andromeda were deleted via `sudo -n rm` (verified). No repo files outside docs/security/2026-12-25/ were modified; nothing committed.

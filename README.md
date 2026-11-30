# ITIS3200-FinalProject

# arp-pin — automatic ARP hardening for the Group 13 lab

Lab layout (example addresses — use your DHCP reservations):

| Device | Role | IP |
|---|---|---|
| GL.iNet router | gateway | 192.168.8.1 |
| OptiPlex, Ubuntu Server 22.04 | target (runs arp-pin) | 192.168.8.100 |
| Kali (bridged networking) | attacker | 192.168.8.x |

## One-time setup (do this BEFORE running any attack)

### 1. Record the router's real MAC (on the target)
```bash
ping -c 2 192.168.8.1
ip neigh show 192.168.8.1        # copy the lladdr value
```
Cross-check it against the router's admin panel or label.

### 2. Give the target SSH-key access to the router
```bash
sudo ssh-keygen -t ed25519 -f /root/.ssh/arp_pin_router -N "" -C arp-pin
sudo cat /root/.ssh/arp_pin_router.pub
```
Add that public key to the router: GL.iNet admin panel → System → Advanced
Settings (LuCI) → System → Administration → SSH-Keys, **or** append it to
`/etc/dropbear/authorized_keys` on the router.

Then connect once by hand so the router's host key is saved (the script
refuses unknown host keys) and check that `ip neigh replace` works on the router:
```bash
sudo ssh -i /root/.ssh/arp_pin_router root@192.168.8.1 'ip neigh show'
```

### 3. Install arp-pin
```bash
sudo ./install.sh
sudo nano /etc/arp-pin/arp-pin.conf     # put in the real GATEWAY_MAC
```

## Test plan (gives the report its evidence)

1. **Trigger the automation:** pull and replug the cable, or run
   `sudo networkctl reconfigure <iface>`.
2. **Check host side:** `sudo arp-pin status` → the gateway shows `PERMANENT`.
3. **Check router side:** `ssh root@192.168.8.1 'ip neigh show 192.168.8.100'` → `PERMANENT`.
4. **Attack:** from Kali, `sudo arpspoof -i eth0 -t 192.168.8.100 192.168.8.1`
   (and the reverse direction in a second terminal).
5. **Show the result:** the gateway MAC on the target hasn't changed; the
   router's entry for the target hasn't changed; and
   `journalctl -t arp-pin` shows the ALERT if the attack was running during a reconnect.
6. **Baseline comparison:** `sudo arp-pin unpin <iface>`, then run the attack
   again and show that the table IS poisoned without the defense.

## Logs
```bash
journalctl -t arp-pin -f
```

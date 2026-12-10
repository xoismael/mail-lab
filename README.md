# Mail Lab 

This lab is setup with the help of DeepSeek V4.1 Flash Free.

## Prerequisites

- Docker (tested with Docker 29.x; no Compose plugin required)
- Linux/macOS shell

Everything else (Postfix, Python, dnsmasq) is built into the image.


---

### Effective config (default)

```
--- hop1 (Vaultwarden MTA) ---
myhostname = hop1.lab.test
mydomain = lab.test
mydestination = localhost, localhost.localdomain        <-- example.com is NOT local

--- hop2 (example.com MX) ---
myhostname = example.com
mydomain = example.com
mydestination = example.com, localhost, localhost.localdomain   <-- example.com IS local
```

### DNS overrides (lab-dns)

```
example.com  MX 10 mail.example.com.   -> 172.28.77.11 (hop2)
forbidden.tld MX 10 mail.forbidden.tld.  -> 172.28.77.10 (sink)
```

### Fixed IPs

| Container | IP | Host port |
|-----------|----|-----------|
| `lab-sink` | 172.28.77.10 | 127.0.0.1:12525 → 25 |
| `lab-hop2` | 172.28.77.11 | 127.0.0.1:10026 → 25 |
| `lab-hop1` | 172.28.77.12 | 127.0.0.1:10025 → 25 |
| `lab-dns`  | 172.28.77.53 | 127.0.0.1:1053 → 53 |

---

## Command reference

```bash
./lab.sh up            # build + start containers (sink container is an idle bash shell)
./lab.sh down          # remove containers + network
./lab.sh ps            # container status


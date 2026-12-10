#!/usr/bin/env bash
set -euo pipefail

# ---------------------------------------------------------------------------
# Role: "sink" = final capture server (stands in for forbidden.tld's MX).
# Role: "mta"  = a Postfix instance (hop1 or hop2).
# ---------------------------------------------------------------------------
if [ "${MODE:-mta}" = "sink" ]; then
  exec bash
fi

# Role: "dns" = local authoritative DNS for example.com / forbidden.tld MX.
if [ "${MODE:-mta}" = "dns" ]; then
  cat > /etc/dnsmasq.conf <<EOF
no-resolv
no-hosts
pid-file=/tmp/dnsmasq.pid
server=${DNS_UPSTREAM:-1.1.1.1}
log-queries
log-facility=-
local=/example.com/
local=/forbidden.tld/
local=/77.28.172.in-addr.arpa/
mx-host=example.com,mail.example.com,10
mx-host=forbidden.tld,mail.forbidden.tld,10
host-record=mail.example.com,${IP_HOP2:-172.28.77.11}
host-record=mail.forbidden.tld,${IP_SINK:-172.28.77.10}
host-record=example.com,${IP_HOP2:-172.28.77.11}
host-record=forbidden.tld,${IP_SINK:-172.28.77.10}
ptr-record=10.77.28.172.in-addr.arpa,mail.forbidden.tld
ptr-record=11.77.28.172.in-addr.arpa,mail.example.com
ptr-record=12.77.28.172.in-addr.arpa,hop1.lab.test
ptr-record=53.77.28.172.in-addr.arpa,dns.lab
EOF
  echo "=== dnsmasq starting ==="
  echo "    example.com  MX -> mail.example.com (${IP_HOP2:-172.28.77.11})"
  echo "    forbidden.tld MX -> mail.forbidden.tld (${IP_SINK:-172.28.77.10})"
  exec dnsmasq -k --conf-file=/etc/dnsmasq.conf
fi

: "${MYHOSTNAME:?set MYHOSTNAME}"
: "${MYDESTINATION:?set MYDESTINATION}"

# Point Postfix directly at the lab resolver (bypasses Docker's 127.0.0.11,
# which does not reliably forward MX queries).
if [ -n "${LAB_DNS:-}" ]; then
  printf 'nameserver %s\noptions ndots:0\n' "$LAB_DNS" > /etc/resolv.conf 2>/dev/null || true
  # smtp/relay run chrooted and read resolv.conf from the queue directory.
  mkdir -p /var/spool/postfix/etc
  printf 'nameserver %s\noptions ndots:0\n' "$LAB_DNS" \
    > /var/spool/postfix/etc/resolv.conf 2>/dev/null || true
fi

postconf -e "myhostname = ${MYHOSTNAME}"
postconf -e "mydomain = ${MYDOMAIN:-${MYHOSTNAME#*.}}"
postconf -e "mydestination = ${MYDESTINATION}"
postconf -e "inet_interfaces = all"
postconf -e "inet_protocols = ipv4"
postconf -e "mynetworks = ${MYNETWORKS:-127.0.0.0/8, 172.16.0.0/12, 10.0.0.0/8, 192.168.0.0/16}"
postconf -e "smtputf8_enable = no"
postconf -e "maillog_file = /dev/stdout"

# Make sure our configured hostname resolves locally (Postfix warns otherwise).
if ! grep -q "[[:space:]]${MYHOSTNAME}\$" /etc/hosts; then
  echo "127.0.0.1 ${MYHOSTNAME}" >> /etc/hosts
fi

exec postfix start-fg

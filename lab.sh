#!/usr/bin/env bash
set -euo pipefail

IMAGE="mail-lab"
NET="mail-net"
H1="lab-hop1"
H2="lab-hop2"
SINK="lab-sink"
DNS="lab-dns"
PORT="${PORT:-10025}" 

IP_SINK="172.28.77.10"
IP_H2="172.28.77.11"
IP_H1="172.28.77.12"
IP_DNS="172.28.77.53"

usage() {
  cat <<EOF
Usage: ./lab.sh <command>
     up                 Build image and start dns + sink container + hop2 + hop1
     down               Stop and remove all lab containers + network
     ps                 Show container status
EOF
}

start_dns() {
  docker rm -f "$DNS" >/dev/null 2>&1 || true
  docker run -d --name "$DNS" --network "$NET" --ip "$IP_DNS" --hostname dns.lab \
    -p 127.0.0.1:1053:53/udp -p 127.0.0.1:1053:53/tcp \
    -e MODE=dns -e DNS_UPSTREAM="${DNS_UPSTREAM:-1.1.1.1}" \
    -e IP_HOP2="$IP_H2" -e IP_SINK="$IP_SINK" \
    "$IMAGE" >/dev/null
}

start_sink() {
  docker rm -f "$SINK" >/dev/null 2>&1 || true
  docker run -dit --name "$SINK" --network "$NET" --ip "$IP_SINK" --hostname mail.forbidden.tld \
    -p 127.0.0.1:12525:25 \
    -e MODE=sink "$IMAGE" >/dev/null
}

start_hop2() {
  docker rm -f "$H2" >/dev/null 2>&1 || true
  docker run -d --name "$H2" --network "$NET" --ip "$IP_H2" --hostname example.com \
    --dns "$IP_DNS" \
    -e LAB_DNS="$IP_DNS" \
    -p 127.0.0.1:10026:25 \
    -e MODE=mta \
    -e MYHOSTNAME=example.com \
    -e MYDOMAIN=example.com \
    -e "MYDESTINATION=example.com, localhost, localhost.localdomain" \
    "$IMAGE" >/dev/null
}

start_hop1() {
  local dest="localhost, localhost.localdomain"
  docker rm -f "$H1" >/dev/null 2>&1 || true
  docker run -d --name "$H1" --network "$NET" --ip "$IP_H1" --hostname hop1.lab.test \
    --dns "$IP_DNS" \
    -e LAB_DNS="$IP_DNS" \
    -p 127.0.0.1:10025:25 \
    -e MODE=mta \
    -e MYHOSTNAME=hop1.lab.test \
    -e MYDOMAIN=lab.test \
    -e "MYDESTINATION=$dest" \
    "$IMAGE" >/dev/null
}

case "${1:-help}" in
  up)
    echo "building image..."
    docker build -t "$IMAGE" .
    docker network create "$NET" --subnet 172.28.77.0/24 >/dev/null 2>&1 || true
    echo "starting dns (MX overrides)..."
    start_dns
    echo "starting sink container (mail.forbidden.tld)..."
    start_sink
    echo "starting hop2 (example.com MX)..."
    start_hop2 yes
    echo "starting hop1 (Vaultwarden MTA)..."
    start_hop1 no
    ;;
  down)
    for c in "$H1" "$H2" "$SINK" "$DNS"; do docker rm -f "$c" >/dev/null 2>&1 || true; done
    docker network rm "$NET" >/dev/null 2>&1 || true
    echo "lab stopped"
    ;;
  ps)     docker ps --filter "name=lab-" --format 'table {{.Names}}\t{{.Ports}}\t{{.Status}}' ;;
  help|-h|--help) usage ;;
  *) usage; exit 1 ;;
esac

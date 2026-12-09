FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

# Install Postfix, Python helpers, and dnsmasq (local MX overrides for the lab).
RUN printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d \
 && chmod +x /usr/sbin/policy-rc.d \
 && apt-get update \
 && echo "postfix postfix/main_mailer_type select Internet Site" | debconf-set-selections \
 && echo "postfix postfix/mailname string lab.local" | debconf-set-selections \
 && apt-get install -y --no-install-recommends postfix python3 python3-aiosmtpd ca-certificates dnsmasq dnsutils \
 && rm -f /usr/sbin/policy-rc.d \
 && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 25 53/tcp 53/udp 2525
ENTRYPOINT ["/entrypoint.sh"]

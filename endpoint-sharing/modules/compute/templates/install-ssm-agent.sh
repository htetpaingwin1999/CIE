#!/bin/bash
set -eu
exec > /var/log/user-data.log 2>&1

# Log DNS before the agent download, including when SSM is unreachable.
{
  echo "DNS TEST START TC-05 ${instance}"
  for host in ssm.${region}.amazonaws.com ssmmessages.${region}.amazonaws.com ec2messages.${region}.amazonaws.com s3.${region}.amazonaws.com s3.ap-southeast-1.amazonaws.com s3.amazonaws.com; do
    echo "Query $host"
    if command -v dig >/dev/null; then
      dig @169.254.169.253 "$host" A +time=2 +tries=1 +noall +comments +answer || true
    else
      echo "dig unavailable"
    fi
    if command -v nslookup >/dev/null; then
      nslookup -type=A "$host" 169.254.169.253 || true
    elif command -v resolvectl >/dev/null; then
      resolvectl query -4 "$host" || true
    else
      getent ahostsv4 "$host" || echo "Lookup failed (DNS status unknown)"
    fi
  done
  echo "DNS TEST END"
} 2>&1 | tee /dev/console

report() {
  echo "LAB SSM TC-05 ${instance} $*" | tee /dev/console
}

# All instances download the agent through Singapore's S3 endpoint.
url=https://s3.ap-southeast-1.amazonaws.com/amazon-ssm-ap-southeast-1/latest/debian_amd64/amazon-ssm-agent.deb
package=$(mktemp --suffix=.deb)
trap 'rm -f "$package"' EXIT
for attempt in {1..20}; do
  if wget --timeout=15 --tries=1 -O "$package" "$url"; then
    report "Singapore S3 download succeeded"
    dpkg -i "$package"
    systemctl enable --now amazon-ssm-agent
    report "agent started"
    exit 0
  fi
  sleep 10
done
report "download failed after 20 attempts"
exit 1

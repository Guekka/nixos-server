#!/usr/bin/env bash
set -eu

stamp=$1
read -r -a dependencies <<< "${BORGMATIC_CHECK_UNITS:-}"
for unit in borgmatic.service "${dependencies[@]}"; do
  result=$(systemctl show "$unit" --property=Result --value)
  if [ "$result" != success ]; then
    echo "$unit last result: $result" >&2
    exit 1
  fi
done

if [ ! -f "$stamp" ]; then
  echo "No successful Borgmatic run recorded at $stamp" >&2
  exit 1
fi

now=$(date +%s)
last_success=$(stat -c %Y "$stamp")
age=$((now - last_success))
if [ "$age" -lt 0 ] || [ "$age" -gt 259200 ]; then
  echo "Borgmatic success marker has an invalid or stale timestamp (age: $age seconds)" >&2
  exit 1
fi

echo "Last successful Borgmatic run: $age seconds ago"

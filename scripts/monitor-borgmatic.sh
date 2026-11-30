#!/usr/bin/env bash
set -eu

check_script=$1
stamp=$2
url_file=$3

if bash "$check_script" "$stamp"; then
  status=0
  suffix=""
else
  status=1
  suffix="/fail"
fi

if ! url=$(<"$url_file"); then
  echo "Cannot read Healthchecks ping URL" >&2
  exit 1
fi
if [[ ! $url =~ ^https://hc-ping\.com/[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$ ]]; then
  echo "Healthchecks ping URL must be a UUID-based HTTPS URL" >&2
  exit 1
fi

if ! response=$(printf 'url = "%s%s"\n' "$url" "$suffix" |
  curl --disable --config - --silent --fail --request POST --data '' \
    --proto '=https' --connect-timeout 10 --max-time 30 --retry 2); then
  echo "Failed to send Healthchecks ping" >&2
  exit 1
fi
if [ "$response" != OK ]; then
  echo "Healthchecks did not acknowledge the ping" >&2
  exit 1
fi

exit "$status"

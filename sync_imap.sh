#!/usr/bin/env bash
set -euo pipefail

# Usage: ./sync_imap.sh [accounts-file]
# First line of the accounts file must contain the source and target IPs separated by TAB:
# OLD_SERVER<TAB>NEW_SERVER

ACCOUNTS_FILE="${1:-accounts.tsv}"

if [[ ! -f "$ACCOUNTS_FILE" ]]; then
  echo "Accounts file not found: $ACCOUNTS_FILE"
  exit 1
fi

# Read first line for servers (assumes first line contains two fields)
read -r file_old file_new < <(head -n 1 "$ACCOUNTS_FILE")

# Allow env override but default to values from the file
OLD_SERVER="${OLD_SERVER:-$file_old}"
NEW_SERVER="${NEW_SERVER:-$file_new}"

# Docker image and platform handling (can override via env)
DOCKER_IMAGE="${DOCKER_IMAGE:-gilleslamiral/imapsync}"
DOCKER_PLATFORM="${DOCKER_PLATFORM:-}"
PLATFORM_FLAG=""
if [[ -n "$DOCKER_PLATFORM" ]]; then
  PLATFORM_FLAG="--platform $DOCKER_PLATFORM"
else
  arch=$(uname -m)
  if [[ "$arch" == arm* || "$arch" == aarch64 ]]; then
    PLATFORM_FLAG="--platform linux/amd64"
  fi
fi

# Ensure Docker image is available (pull if missing)
if ! docker image inspect "${DOCKER_IMAGE}:latest" >/dev/null 2>&1; then
  echo "Docker image ${DOCKER_IMAGE} not found locally — pulling..."
  docker pull $PLATFORM_FLAG "${DOCKER_IMAGE}" || { echo "Failed to pull ${DOCKER_IMAGE}"; exit 1; }
fi

echo "Using OLD_SERVER=$OLD_SERVER  NEW_SERVER=$NEW_SERVER"

# Parallelism: allow up to P concurrent syncs (default: 1)
P="${P:-1}"
if ! [[ "$P" =~ ^[0-9]+$ ]] || [ "$P" -lt 1 ]; then
  P=1
fi

run_sync() {
  local email="$1" pass="$2"
  echo "============================"
  echo "Syncing: $email"
  echo "From: $OLD_SERVER  -> To: $NEW_SERVER"

  docker run --rm $PLATFORM_FLAG "$DOCKER_IMAGE" imapsync \
    --host1 "$OLD_SERVER" --user1 "$email" --password1 "$pass" --port1 993 --ssl1 \
    --host2 "$NEW_SERVER" --user2 "$email" --password2 "$pass" --port2 993 --ssl2 \
    --no-modulesversion
  local rc=$?
  if [ $rc -ne 0 ]; then
    echo "imapsync failed for $email"
  else
    echo "Finished: $email"
  fi
}

# Process accounts starting from second line, launching background jobs up to P
declare -a pids=()
while IFS=$'\t' read -r email pass || [[ -n "$email" ]]; do
  [[ -z "$email" || "${email:0:1}" == "#" ]] && continue

  run_sync "$email" "$pass" &
  pids+=("$!")

  # If we've reached P concurrent jobs, wait for the first to finish
  while [ "${#pids[@]}" -ge "$P" ]; do
    wait "${pids[0]}"
    pids=("${pids[@]:1}")
  done
done < <(tail -n +2 "$ACCOUNTS_FILE")

# Wait for remaining background jobs
for pid in "${pids[@]}"; do
  wait "$pid"
done

echo "All done."

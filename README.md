# IMAP Migration

This repository helps migrate IMAP mailboxes from an old server to a new server using a Dockerized `imapsync` image.

**Files:**
- [sync_imap.sh](sync_imap.sh) — migration script (run from repository root)
- [accounts.tsv](accounts.tsv) — accounts list and servers

## Prerequisites
- Docker installed and functional on the host.

## `accounts.tsv` format
- Line 1: source and target server IPs separated by a TAB: `OLD_SERVER<TAB>NEW_SERVER`
- Lines 2+: one account per line, tab-separated: `email<TAB>password`
- Lines starting with `#` or empty lines are ignored.

Example `accounts.tsv`:
```text
1.2.3.4	5.6.7.8
j.doe@example.com	dopepass123
m.doe@example.cpm   dopepass123
...
```

## Usage
Make the script executable and run it from the repository root:

```bash
chmod +x sync_imap.sh
./sync_imap.sh            # reads accounts.tsv by default
./sync_imap.sh my_file.tsv
```

Override servers from the environment:

```bash
OLD_SERVER=1.2.3.4 NEW_SERVER=5.6.7.8 ./sync_imap.sh
```

Force platform on Apple Silicon (if needed):

```bash
DOCKER_PLATFORM=linux/amd64 ./sync_imap.sh
```

## Environment variables
- `DOCKER_IMAGE` — Docker image to use (default `gilleslamiral/imapsync`).
- `DOCKER_PLATFORM` — optional platform passed to Docker (e.g. `linux/amd64`).
- `OLD_SERVER`, `NEW_SERVER` — override server IPs from the file.

## Notes
- The script pulls the Docker image if missing and runs `imapsync` inside the container.
- The container runs `imapsync` with SSL on port 993 for both sides.
- There is no dry-run mode; test carefully or ask me to add a `--dry-run` option.

If you'd like, I can add verbose logging, a dry-run flag, or parallel sync support.

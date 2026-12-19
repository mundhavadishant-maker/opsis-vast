#!/usr/bin/env bash
# opsis-kit: shared settings and helpers. Sourced by every opsis-* command.

export OPSIS_HOME=/opt/opsis
export KIT=/opt/opsis-kit
export DATA=/workspace/opsis-data
export LOGDIR=/var/log/opsis
export RUNDIR=/run/opsis
export PG_MAJOR="${PG_MAJOR:-18}"
export DB_URL_PLAIN="postgresql://studio:studio@127.0.0.1:5432/studio"

REMOTE_NAME="${OPSIS_REMOTE_NAME:-gdrive}"
REMOTE="${OPSIS_REMOTE:-${REMOTE_NAME}:opsis-backup}"

# Folders mirrored with Google Drive:  "<local path>|<folder name on Drive>"
SYNC_DIRS=(
  "$DATA/media|media"
  "/workspace/projects|projects"
  "/workspace/scripts|scripts"
  "/workspace/workflows|workflows"
)
EXCL=(--exclude ".ipynb_checkpoints/**" --exclude "__pycache__/**" --exclude "*.tmp" --exclude "*.partial")
COPY_FLAGS=(--update --transfers 4 --checkers 8 --drive-chunk-size 64M --stats 30s --stats-log-level NOTICE --stats-one-line)

log()  { echo "[$(date +%H:%M:%S)] $*"; }
warn() { echo "[$(date +%H:%M:%S)] ⚠️  $*" >&2; }
die()  { echo "❌ $*" >&2; exit 1; }

# Rebuild rclone.conf from the RCLONE_CONF_B64 variable (set in Vast.ai).
setup_rclone_conf() {
  if [ -n "${RCLONE_CONF_B64:-}" ]; then
    local d="${HOME:-/root}/.config/rclone"
    mkdir -p "$d"
    ( umask 077; echo "$RCLONE_CONF_B64" | base64 -d > "$d/rclone.conf" ) \
      || warn "RCLONE_CONF_B64 could not be decoded — please re-check the variable."
  fi
}

# Stop with a clear message unless Google Drive is reachable and writable.
require_remote() {
  setup_rclone_conf
  command -v rclone >/dev/null 2>&1 || die "rclone is not installed."
  rclone listremotes 2>/dev/null | grep -qx "${REMOTE_NAME}:" \
    || die "rclone remote '${REMOTE_NAME}' Not found. Set the RCLONE_CONF_B64 variable in Vast.ai."
  rclone mkdir "$REMOTE" >/dev/null 2>&1 \
    || die "Google Drive not reached (check token or network)."
}

port_open() { (echo > "/dev/tcp/127.0.0.1/$1") >/dev/null 2>&1; }

# wait_port <port> <seconds>
wait_port() {
  local p="$1" t="${2:-60}" i=0
  while [ "$i" -lt "$t" ]; do
    port_open "$p" && return 0
    sleep 2; i=$((i + 2))
  done
  return 1
}

# Print the folder where ComfyUI keeps its models (models/).
find_comfy_models() {
  local d
  for d in "${COMFY_MODELS_DIR:-}" /workspace/ComfyUI/models /opt/ComfyUI/models /ComfyUI/models; do
    if [ -n "$d" ] && [ -d "$d" ]; then echo "$d"; return 0; fi
  done
  d=$(find /workspace /opt /root -maxdepth 4 -type d -name models -path "*ComfyUI*" 2>/dev/null | head -n1)
  if [ -n "$d" ]; then echo "$d"; return 0; fi
  return 1
}

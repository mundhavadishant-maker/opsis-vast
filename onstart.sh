# ---- Vast.ai template → "On-start Script" (paste exactly this) ----
# Boot runs in the background FIRST, so it cannot be blocked by entrypoint.sh.
nohup opsis-boot > /var/log/opsis-boot.log 2>&1 &

# Original ComfyUI start-up of the Vast.ai image (keep as it was):
entrypoint.sh

#!/bin/bash
# Transcodes a generated AAC test tone through a racoder image and verifies
# that the output stream is MP3.
# Usage: ./smoke-test.sh <image> [local-port]

set -euo pipefail

IMAGE="${1:?Usage: $0 <image> [local-port]}"
LOCAL_PORT="${2:-3002}"
CONTAINER="racoder-smoke-test"
WORK_DIR="$(mktemp -d)"

cleanup() {
  docker stop "$CONTAINER" >/dev/null 2>&1 || true
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

# Generate a 60-second AAC test tone using the image's own FFmpeg
docker run --rm --entrypoint ffmpeg "$IMAGE" \
  -loglevel error -f lavfi -i sine=frequency=440:duration=60 \
  -c:a aac -f adts pipe:1 >"$WORK_DIR/tone.aac"
chmod a+r "$WORK_DIR/tone.aac"

docker run -d \
  --rm \
  --name "$CONTAINER" \
  --env INPUT_STREAM="file:///media/tone.aac" \
  --env OUTPUT_PATH="/tone" \
  --volume "$WORK_DIR/tone.aac:/media/tone.aac:ro" \
  --publish "$LOCAL_PORT:3000" \
  "$IMAGE" >/dev/null

# Wait for container to start
sleep 5

# Record ~5 seconds of the output stream (curl exits 28 on timeout)
curl -s --max-time 5 -o "$WORK_DIR/out.mp3" "http://localhost:$LOCAL_PORT/tone" || [ $? -eq 28 ]

docker logs "$CONTAINER"

# Expect at least ~2 seconds of 128 kbit/s audio
SIZE=$(wc -c <"$WORK_DIR/out.mp3" | tr -d ' ')
echo "Received $SIZE bytes"
[ "$SIZE" -gt 32000 ] || { echo "Output too small"; exit 1; }

# Verify the output decodes as MP3
CODEC=$(docker run --rm -i --entrypoint ffprobe "$IMAGE" \
  -v error -show_entries stream=codec_name -of csv=p=0 pipe:0 <"$WORK_DIR/out.mp3")
echo "Detected codec: $CODEC"
[ "$CODEC" = "mp3" ] || { echo "Expected mp3 output"; exit 1; }

echo "Smoke test passed"

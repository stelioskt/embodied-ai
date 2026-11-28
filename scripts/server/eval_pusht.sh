#!/usr/bin/env bash
# Usage: bash scripts/server/eval_pusht.sh [episode_steps] [episodes] [checkpoint]
set -euo pipefail
cd "$(dirname "$0")/../.."

STEPS="${1:-300}"
EPISODES="${2:-50}"
CHECKPOINT="${3:-outputs/train/diffusion_pusht_full/checkpoints/020000/pretrained_model}"
SEED="${SEED:-1000}"

for value in "$STEPS" "$EPISODES" "$SEED"; do
  if ! [[ "$value" =~ ^[0-9]+$ ]]; then
    echo "Episode length, episode count and seed must be integers." >&2
    exit 2
  fi
done
if (( STEPS < 1 || EPISODES < 1 )); then
  echo "Episode length and episode count must be positive." >&2
  exit 2
fi
if [[ ! -f "$CHECKPOINT/config.json" ]]; then
  echo "Checkpoint config not found: $CHECKPOINT/config.json" >&2
  exit 2
fi

export SDL_VIDEODRIVER=dummy
export MUJOCO_GL=egl
OUT="outputs/eval/pusht_$(date +%Y%m%d_%H%M%S)_${RANDOM}"

.venv/bin/lerobot-eval \
  --policy.path="$CHECKPOINT" \
  --policy.device=cuda \
  --env.type=pusht \
  --env.episode_length="$STEPS" \
  --eval.n_episodes="$EPISODES" \
  --eval.batch_size=10 \
  --eval.use_async_envs=false \
  --seed="$SEED" \
  --output_dir="$OUT"

echo "Checkpoint: $CHECKPOINT"
echo "Results: $OUT"

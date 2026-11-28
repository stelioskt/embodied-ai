"""Print a CSV row from a PushT evaluation, ready to save in results/.

Usage: python scripts/server/summarize_pusht.py eval_info.json --model diffusion_20k --episode-steps 300
Episode length and model name are supplied because eval_info.json does not store them.
"""

import argparse
import csv
import json
import sys
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("evaluation", type=Path)
parser.add_argument("--model", required=True)
parser.add_argument("--episode-steps", type=int, required=True)
args = parser.parse_args()
if args.episode_steps < 1:
    parser.error("--episode-steps must be positive")

info = json.loads(args.evaluation.read_text())
tasks = info["per_task"]
if len(tasks) != 1 or tasks[0]["task_group"] != "pusht":
    parser.error("Expected one PushT task")
metrics = tasks[0]["metrics"]
successes = metrics["successes"]
rewards = metrics["max_rewards"]
if not successes or len(successes) != len(rewards):
    parser.error("Expected matching, nonempty success and reward lists")

writer = csv.writer(sys.stdout)
writer.writerow(["model", "episode_steps", "episodes", "successes", "success_rate", "avg_max_reward", "source"])
writer.writerow([
    args.model, args.episode_steps, len(successes), sum(successes),
    f"{sum(successes) / len(successes):.3f}",
    f"{sum(rewards) / len(rewards):.3f}", args.evaluation.as_posix(),
])

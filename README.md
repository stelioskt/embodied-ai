# embodied-ai

Embodied AI / VLA project built on [LeRobot](https://github.com/huggingface/lerobot).

## Architecture

| Machine | Role |
|---|---|
| Laptop (Windows) | Robot side: calibration, teleoperation, data recording, running policies on the robot |
| Server (RTX 4080, Linux) | Compute side: training, headless simulation, evaluation |
| Hugging Face Hub | Transfer point for datasets and checkpoints |
| GitHub | Code and configs (this repo), cloned on both machines |
| Weights & Biases | Training logs |

See [docs/architecture.md](docs/architecture.md) for the data flow and phases.

## Layout

```
configs/            train / eval configs
scripts/laptop/     setup + robot-side scripts
scripts/server/     setup + training / sim scripts
docs/               architecture and setup notes
notebooks/          exploration
third_party/lerobot LeRobot, pinned as a git submodule
data/, outputs/     git-ignored; real artifacts live on the Hub
```

## Setup

Clone with submodules:

```bash
git clone --recurse-submodules <repo-url>
```

Laptop (PowerShell):

```powershell
.\scripts\laptop\setup.ps1
```

Server (bash):

```bash
bash scripts/server/setup.sh
```

Both create `.venv` with Python 3.12 and install LeRobot editable from `third_party/lerobot`.

## Progress

The simulation pipeline works. My 20,000-step Diffusion Policy completed 7/50 PushT
trials with a 300-step limit. The pretrained reference completed 31/50. BC and ACT
results are still missing.

- [Observations and next steps](docs/observations.md)
- [Saved results](results/pusht.csv)
- [Dataset exploration](notebooks/01_explore_pusht.ipynb) (outputs still need saving)

## Running the PushT experiments

Train a smoke test first, then a full run:

```bash
bash scripts/server/train_pusht.sh smoke
bash scripts/server/train_pusht.sh full
```

The training script also accepts `POLICY=act`. Each policy gets its own output
folder. A full run currently means 20,000 steps, not a converged model.

Evaluate the existing Diffusion checkpoint with 50 episodes and a 300-step limit:

```bash
bash scripts/server/eval_pusht.sh 300 50
```

For ACT or another checkpoint, pass its directory as the third argument:

```bash
bash scripts/server/eval_pusht.sh 300 50 outputs/train/act_pusht_full/checkpoints/020000/pretrained_model
```

Both use seed 1000 by default; set `SEED` to change it. Each evaluation gets a new
output folder. To evaluate the pretrained reference using the existing converted
checkpoint at `outputs/models/diffusion_pusht_migrated`:

```bash
bash scripts/server/eval_pretrained_pusht.sh 50 300
```

Print a results row from a completed evaluation:

```bash
python scripts/server/summarize_pusht.py outputs/eval/<run>/eval_info.json --model diffusion_20k --episode-steps 300
```

Copy the row into `results/pusht.csv` after checking the model name and episode
limit. Keep the header only once. Raw evaluation files and videos are ignored by
Git; the CSV keeps a small record of the numbers, but is not a backup of the runs.

## Adding the next parts

Keep the current folders. Add files when there is work to put in them:

- `scripts/server/`: training and evaluation; use names such as `train_bc.py` and `train_smolvla.sh`.
- `scripts/laptop/`: recording and running policies on the real arm.
- `notebooks/`: numbered explorations, starting with `01_explore_pusht.ipynb`.
- `configs/`: experiment settings when they need a separate file.
- `results/`: small CSV tables, named by task or study.
- `docs/observations.md`: setup and Project A notes. Add `project-b.md` and `project-c.md` when those stages start.

In the notes, use the plan's step IDs and write what I wanted to try, what I ran,
what happened and what I want to check next. Keep untested explanations separate
from results. There is no need for a new directory for every experiment.

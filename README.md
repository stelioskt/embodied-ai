# embodied-ai

Embodied AI / VLA project built on [LeRobot](https://github.com/huggingface/lerobot).

## Architecture

| Machine | Role |
|---|---|
| Laptop (Windows) | Robot side: calibration, teleoperation, data recording, running policies on the robot |
| Server (RTX 4080, Linux) | Compute side: training, headless simulation, evaluation |
| Hugging Face Hub | Transfer point for datasets and checkpoints |
| GitHub | Code and configs (this repo), cloned on both machines |

On the laptop, the SO-101 leader drives the follower during teleoperation, and
two cameras record the demonstration. Reviewed datasets go to the Hub. The
server pulls the datasets, trains policies, and evaluates in simulation.
Transfer the checkpoint and its processor files back to the laptop for real-arm
rollouts. Use the same LeRobot commit on both machines. The PushT scripts
disable Hub uploads, so back up the local checkpoints and rollout videos
before clearing the server. Training logs are local for the recorded runs.

Start with ACT on one physical task, then use that ACT result as the baseline
for SmolVLA.

- [SO-101 hardware, calibration, recording, and rollout](docs/so101.md)
- [Project observations and results](docs/observations.md)
- [Papers and study notes](docs/papers.md)
- [Full project plan](#project-plan)

## Layout

```
configs/            train / eval configs
scripts/laptop/     setup + robot-side scripts
scripts/server/     setup + training / sim scripts
  pusht_bc/         image-only PushT policy, training, and evaluation
docs/               architecture and setup notes
notebooks/          exploration
third_party/lerobot LeRobot, pinned as a git submodule
data/, outputs/     local datasets, checkpoints, and rollout artifacts (git-ignored)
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
Run `git submodule update --init --recursive` on existing clones.
The Windows laptop uses PyAV for video after TorchCodec failed to load.
See the [SO-101 runbook](docs/so101.md) for camera and motor dependencies.

## Progress

With a 300-step limit, image-only behavior cloning and ACT each completed
0/50 PushT trials. ACT got closer to the target on average. The 20,000-step
Diffusion Policy completed 7/50, and the pretrained Diffusion reference
completed 31/50.

- [Observations and next steps](docs/observations.md)
- [Saved results](results/pusht.csv)
- [Dataset exploration](notebooks/01_explore_pusht.ipynb)
- [SO-101 recording and evaluation](docs/so101.md)

## Running the PushT experiments

### Behavior cloning

The behavior-cloning policy reads one RGB image and predicts one `(x, y)`
target for the pusher. Start with the eight-frame check, then train on the
demonstrations and evaluate the saved model. Run these from the repo root
after server setup.

```bash
.venv/bin/python -m scripts.server.pusht_bc.train --tiny \
  --output-dir outputs/train/bc_pusht_tiny
.venv/bin/python -m scripts.server.pusht_bc.train \
  --output-dir outputs/train/bc_pusht_full
.venv/bin/python -m scripts.server.pusht_bc.evaluate \
  outputs/train/bc_pusht_full/checkpoint --output-dir outputs/eval/bc_pusht_full
```

Training holds out 10% of the demonstration episodes, saves the model with the
lowest validation error, and records the split and per-epoch loss next to the
checkpoint. Separate output paths keep repeated runs from overwriting earlier
ones. Use `--workers 0` if parallel video loading is unavailable.
Evaluation uses 50 trials, a 300-step cap, and seed 1000 by default. It saves
`eval_info.json` and one rollout video.

For the demonstration sweep, run the same training and evaluation with
`--train-fraction 0.1`, `0.5`, and `1.0` and give each run its own output
directory. The smallest subset is contained in the middle subset, which is
contained in the full training set. The 21 validation episodes stay fixed.
The [data-sweep plot](results/bc_data_sweep.png) shows rollout results.

### LeRobot policies

Train a smoke test first, then a full run:

```bash
bash scripts/server/train_pusht.sh smoke
bash scripts/server/train_pusht.sh full
```

The training script also accepts `POLICY=act`. Each policy gets its own output
folder. A full run uses a fixed budget of 20,000 training steps.

To reproduce the ACT run, use the dataset revision below and save a checkpoint
every 5,000 steps:

```bash
POLICY=act bash scripts/server/train_pusht.sh smoke \
  --dataset.revision=b1c3ecbae7f244acc039a3dbc255a00dad1372b9 --dataset.video_backend=pyav
POLICY=act bash scripts/server/train_pusht.sh full \
  --dataset.revision=b1c3ecbae7f244acc039a3dbc255a00dad1372b9 --dataset.video_backend=pyav \
  --save_freq=5000
```

Evaluate the existing Diffusion checkpoint with 50 episodes and a 300-step limit:

```bash
bash scripts/server/eval_pusht.sh 300 50
```

For ACT or another checkpoint, pass its directory as the third argument:

```bash
bash scripts/server/eval_pusht.sh 300 50 outputs/train/act_pusht_full/checkpoints/020000/pretrained_model
```

Both use seed 1000 by default; set `SEED` to change it. Each evaluation gets a new
output folder. To vary how often the 20,000-step Diffusion Policy replans,
evaluate the same checkpoint twice:

```bash
checkpoint=outputs/train/diffusion_pusht_full/checkpoints/020000/pretrained_model
SEED=1000 bash scripts/server/eval_pusht.sh 300 50 "$checkpoint" --policy.n_action_steps=32
SEED=1000 bash scripts/server/eval_pusht.sh 300 50 "$checkpoint" --policy.n_action_steps=8
```

To evaluate the pretrained reference using the existing converted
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

## Project plan

See [Papers and reading notes](docs/papers.md) for the reading list and [Observations](docs/observations.md) for completed work.

Original schedule from October 19, 2026. Progress follows the milestone checkboxes.

This plan takes you from zero robotics experience to a real-robot VLA project in about 25 weeks at 8 to 10 hours per week. It has four stages, and every step below has a time estimate, a link, and a clear "done when" check, so you always know what to do next.

| Stage | Weeks | Starts | You end with |
| --- | --- | --- | --- |
| 0. Learn and set up | 1 | Mon 26 Oct | Working toolchain, core concepts |
| 1. Project A: Imitation learning | 2 to 7 | Mon 2 Nov | A robot arm that does a task on its own |
| 2. Project B: VLA fine-tuning study | 8 to 15 | Mon 14 Dec | A comparison study of VLAs on a real robot |
| 3. Project C: Research | 16 to 25 | Mon 8 Feb | An original result and a preprint |

Stage 2 includes one buffer week for the holidays. An optional 2-week reinforcement learning stage (Stage 1+) can follow Stage 1; it moves later stages back by 2 weeks.

### What you need before starting

A serious project needs four things from you: protected time, a working setup, a small budget, and the habit of writing down results. Tick these off before Week 1.

**Time**

- [ ] Block two fixed sessions in your calendar every week: one weekday evening (3 h) and one weekend block (5 to 6 h). Treat them like PwC meetings.
- [ ] Accept that steps marked "GPU time" run unattended for hours. Start them before you sleep or go to work.

**Computer**

- [ ] A laptop running Windows for the robot, cameras, and LeRobot recording.
- [ ] You do NOT need your own GPU. This project uses the existing RTX 4080 server. Cloud GPUs are a fallback if local capacity is insufficient.

**Accounts (free, 20 min total)**

- [x] [GitHub](https://github.com): your public repo
- [x] [Hugging Face](https://huggingface.co): datasets and trained models
- [ ] Configure experiment tracking before Project B.

**Money (about €350 to 600 over 6 months)**

| Item | Cost | Buy in |
| --- | --- | --- |
| SO-101 leader and follower kit with self-printed frames | €150 to 300 | Week 2 |
| Wrist camera and existing fixed scene webcam | €40 to 80 | Week 2 |
| Small objects, tape, table mat | €20 | Week 5 |

**Space**

- [ ] A table corner of about 80 × 60 cm that can stay set up for weeks, with steady lighting. Moving the setup changes what the cameras see and breaks trained policies.

### Stage 0: Learn and set up (Week 1, 26 Oct to 1 Nov, about 10 h)

By Sunday you understand what you are building and your computer can run robot learning code. Don't aim for mastery: everything deepens during the projects.

**Session 1 (3 h): The big picture**

- [x] **S1. What robot learning is** (1.5 h). Read all pages of Units 0 and 1 of the [Hugging Face Robotics Course](https://huggingface.co/learn/robotics-course/en/unit0/1). Answer after:
  1. What limits of classical, hand-programmed robotics does learning address?
  2. What does LeRobot provide (datasets, policies, hardware support)?
  3. What is one episode of a robot dataset made of?
- [x] **S2. Imitation learning** (1.5 h). Watch CS285 Lecture 2, "Supervised Learning of Behaviors" (video and slides linked on the [CS285 Fall 2023 page](https://rail.eecs.berkeley.edu/deeprlcourse-fa23/)). Answer after:
  1. How is behavior cloning written as a supervised learning problem?
  2. Why do small errors compound over an episode (distribution shift)?
  3. How does DAgger fix this, and why is it hard to use with a human demonstrator?
  4. Why does averaging demonstrations that solve the task in different ways produce a bad action?

**Session 2 (3 h): Setup**

- [ ] **S3. Create the accounts** from "What you need" (20 min).
- [x] **S4. Install LeRobot** (1.5 h, first installs often hit errors). Follow the [LeRobot installation guide](https://huggingface.co/docs/lerobot/installation). *Done when:* `python -c "import lerobot"` runs without errors.
- [x] **S5. Create your repo** `embodied-ai-journey` on GitHub with a README (20 min).
- [x] **S6. Run a trained robot policy** (40 min). Run LeRobot's evaluation script with the pretrained Diffusion Policy for PushT ([model](https://huggingface.co/lerobot/diffusion_pusht)) and save the rollout video. *Done when:* you have a video of the simulated robot pushing the T block.

**Session 3 (3 h): Data and VLAs**

- [x] **S7. Look inside a dataset** (1.5 h). Load the [PushT dataset](https://huggingface.co/datasets/lerobot/pusht) in the dataset notebook and print the observation keys, image size, action dimension, and fps. Plot one episode's actions over time. *Done when:* the notebook is committed to your repo.
- [ ] **S8. What a VLA is** (1.5 h). Read the Abstract, Section 1 and Section 3 (the model) of [OpenVLA](https://arxiv.org/abs/2406.09246), then the Abstract, Section I and Section IV (the model) of [π0](https://arxiv.org/abs/2410.24164). Answer after:
  1. Which vision-language model is OpenVLA built on, and what is added to it?
  2. How does OpenVLA turn a continuous action into tokens?
  3. What is π0's action expert, and why does it output a chunk of actions instead of one?
  4. Why might continuous outputs suit smooth, fast control better than tokens?

**Sunday (1 h)**

- [ ] **S9. Write the Week 1 reflection in `docs/observations.md`** and ask me to quiz you on S1 to S8. *Done when:* you answer my 5 questions without notes.

Robotics math (frames, kinematics) is deliberately not here. You will learn it in Week 5, when you have a real arm in front of you and it actually matters.

### Stage 1: Project A, Imitation learning (Weeks 2 to 7, 2 Nov to 13 Dec)

Project A answers one question: *how much better are ACT and Diffusion Policy than plain behavior cloning, in simulation and on a real arm?* You end with a robot arm doing a pick-and-place task on its own, trained from your demonstrations.

**Week 2 (2 Nov): Behavior cloning from scratch (8 h)**

- [x] **A1. Order the hardware** (1 h). Order the SO-101 kit ([parts list and sellers](https://github.com/TheRobotStudio/SO-ARM100)) and 2 webcams. *Done when:* the order is placed. Delivery takes 1 to 3 weeks.
- [x] **A2. Write behavior cloning yourself** (5 h). In PyTorch: a small CNN encoder + MLP that maps a PushT image to an action, trained on the PushT dataset with MSE loss. *Done when:* training loss goes down and you have a saved model.
- [x] **A3. Evaluate it** (2 h). Run 50 rollouts in the PushT simulation and record the average score. *Done when:* you have one number and one video.

**Week 3 (9 Nov): Break it on purpose (8 h + GPU time)**

- [x] **A4. Data sweep** (3 h). Retrain BC on 10%, 50% and 100% of the data and evaluate each. *Done when:* you have a plot of score vs dataset size.
- [ ] **A5. Read ACT** (3 h). Read Section IV (Action Chunking with Transformers) of the [ACT paper](https://arxiv.org/abs/2304.13705) in full; skim Section III (hardware). Answer after:
  1. What is action chunking, and how does it reduce compounding error?
  2. What does temporal ensembling do at test time?
  3. Why is ACT trained as a conditional VAE rather than with a plain regression loss?
  4. Which ACT hyperparameter would you change first if the robot moved jerkily?
- [x] **A6. Write it up** (2 h). Document setup and link the plot and failure observations from the README.

**Week 4 (16 Nov): ACT and Diffusion Policy in simulation (8 h + GPU time)**

- [x] **A7. Train ACT on PushT** with LeRobot on the RTX 4080 server (2 h, plus 4 to 8 h of GPU time). *Done when:* it is evaluated with the same 50 rollouts as A3.
- [ ] **A8. Read Diffusion Policy** (3 h). Read Sections 1 to 3 (introduction, formulation, key design decisions) of [Diffusion Policy](https://arxiv.org/abs/2303.04137). Answer after:
  1. How does the denoising process turn noise into an action sequence?
  2. Why does it handle multimodal demonstrations where behavior cloning fails?
  3. Why does it predict a sequence of actions but execute only part of it?
  4. What is the trade-off between its CNN and transformer versions?
- [x] **A9. Train Diffusion Policy on PushT** (2 h, plus GPU time). Same evaluation. *Done when:* you have scores for all three models.
- [x] **A10. Comparison table** (1 h). BC vs ACT vs Diffusion Policy, using the same evaluation protocol. Record demonstration counts, model inputs, training budgets, and execution intervals alongside the comparison.

**Week 5 (23 Nov): Build the arm (8 to 10 h)**

- [ ] **A11. Assemble the SO-101** (4 to 6 h). Follow the [LeRobot SO-101 guide](https://huggingface.co/docs/lerobot/en/so101): configure motors, assemble, calibrate both arms. *Done when:* the follower copies the leader smoothly.
- [ ] **A12. Learn the arm's math** (3 h). Watch 5 short free videos (about 25 min) on the [Modern Robotics video page](https://hades.mech.northwestern.edu/index.php/Modern_Robotics_Videos): 3.2.1 Rotation Matrices (parts 1 and 2), 3.3.1 Homogeneous Transformation Matrices, 4.1.1 Product of Exponentials Formula in the Space Frame, and the Forward Kinematics Example. Then read the same sections (3.2.1, 3.3.1, 4.1) in the free [book PDF](https://hades.mech.northwestern.edu/index.php/Modern_Robotics). Nothing else from this course. Answer after:
  1. What does a 3×3 rotation matrix represent, and why is its inverse its transpose?
  2. What does a 4×4 homogeneous transformation matrix contain?
  3. How does forward kinematics combine your arm's joint angles into the gripper pose?
  4. Does your SO-101 dataset record actions in joint space or end-effector space? What would change if it were the other?

**Week 6 (30 Nov): Your own data (8 h + GPU time)**

- [ ] **A13. Fix the scene** (1 h). Mount both cameras, tape start positions for the object, and keep the lighting steady.
- [ ] **A14. Record 50 demonstrations** of one task, such as "put the cube in the bowl" (3 h, including resets). *Done when:* the dataset is uploaded to your Hugging Face account.
- [ ] **A15. Train ACT on your data** on the RTX 4080 server (2 h setup, plus 3 to 6 h of GPU time). *Done when:* the trained model is on the Hugging Face Hub.
- [ ] **A16. First real rollouts** (2 h). Run the policy on the arm 5 times and watch how it fails.

**Week 7 (7 Dec): Evaluate and publish (8 to 10 h)**

- [ ] **A17. Proper evaluation** (3 h). Run 20 trials from the taped positions and 20 from new positions, logging success or failure and the failure type. *Done when:* you have a results table with counts, such as 14/20.
- [ ] **A18. Demo video** (2 h). Make a 60-second video: the task, successes, and one failure.
- [ ] **A19. Project A README** (4 h). Cover the question, setup, results (sim table + real table), the video, and lessons learned. *Done when:* someone outside robotics could understand it in 5 minutes.

**CV line after Stage 1:** *Implemented behavior cloning, ACT and Diffusion Policy for visuomotor control; deployed ACT on a 6-DoF arm trained from 50 teleoperated demonstrations (X/20 success on held-out positions).*

### Optional Stage 1+: Reinforcement learning on top of imitation (2 weeks, about 18 h)

This stage answers: *can reinforcement learning improve a behavior-cloning policy beyond the demonstrations it learned from?* It runs entirely in simulation, on the PushT task you already know, so it needs no hardware and little money. It teaches the "imitation first, then RL" recipe that modern VLAs are moving toward.

Do it right after Week 7. It pushes Stages 2 and 3 back by 2 weeks. If you skip it, the rest of the plan is unchanged.

**The method: residual RL.** Your Project A behavior-cloning policy stays frozen. A small new policy learns a correction that is added to its action, trained with PPO using PushT's built-in reward (how much of the target area the T block covers). The BC policy gives a good starting point, and RL only has to learn the fix.

**Week 1+a: RL basics (9 h)**

- [ ] **R1. Policy gradients** (2.5 h). Watch CS285 Lecture 4 (Introduction to RL) and Lecture 5 (Policy Gradients) on the [CS285 Fall 2023 page](https://rail.eecs.berkeley.edu/deeprlcourse-fa23/). Answer after:
  1. What are a Markov decision process, a reward and a return?
  2. What does the policy gradient estimate, and why is it so noisy?
  3. What is a baseline, and how does it reduce that noise?
- [ ] **R2. PPO** (1.5 h). Read the [Spinning Up PPO page](https://spinningup.openai.com/en/latest/algorithms/ppo.html) ("Background" and "Pseudocode" only). Answer after:
  1. What does PPO's clipping stop from happening?
  2. What is the advantage function, and why does PPO need it?
  3. Why is PPO called on-policy, and what does that cost in data?
- [ ] **R3. Residual policy learning** (1 h). Read the Abstract and Section III (method) of [Residual Policy Learning](https://arxiv.org/abs/1812.06298). Answer after:
  1. How is the final action built from the base policy and the residual?
  2. Why does starting from a decent base policy make RL easier?
  3. Why initialize the residual to output zero?
- [ ] **R4. First PPO run** (4 h). Install [Stable-Baselines3](https://stable-baselines3.readthedocs.io/en/master/modules/ppo.html) and train PPO from scratch on PushT with state observations ([gym-pusht](https://github.com/huggingface/gym-pusht), `obs_type="state"`), logging to Weights & Biases. *Done when:* you have a reward curve, even a poor one. This is your "RL alone" baseline.

**Week 1+b: Residual RL (9 h + CPU/GPU time)**

- [ ] **R5. Train a state-based BC policy** (2 h). Retrain your A2 behavior cloning on PushT state observations instead of images (much faster for RL). *Done when:* it is evaluated with 50 rollouts, as in A3.
- [ ] **R6. Build the residual wrapper** (3 h). Write a Gymnasium wrapper that runs your frozen BC policy and adds the PPO agent's output, scaled small (e.g. ×0.1) at first. *Done when:* an untrained agent gives the same score as BC alone.
- [ ] **R7. Train and compare** (2 h, plus several hours of training). Train PPO through the wrapper. *Done when:* you have one plot with three curves (BC alone, PPO alone, BC + residual PPO) and a 50-rollout score for each.
- [ ] **R8. Write it up** (2 h). Add a README section with the question, plot, scores, and what RL fixed or broke. Include videos of BC vs BC + RL.

**CV line after Stage 1+:** *Improved a behavior-cloning manipulation policy with residual reinforcement learning (PPO) in simulation, raising success from X% to Y% over the demonstrations alone.*

**Going further (Project C option C2):** [DPPO](https://arxiv.org/abs/2409.00588) fine-tunes a Diffusion Policy directly with PPO, and it is the natural next paper if you want RL in Project C.

### Stage 2: Project B, VLA fine-tuning study (Weeks 8 to 15, 14 Dec to 7 Feb)

Project B answers: *how many demonstrations does a pretrained VLA need to beat ACT trained from scratch, and does pretraining help with new objects and new instructions?* You move from small task-specific models to robot foundation models.

**Week 8 (14 Dec): First VLA on your arm (8 h + GPU time)**

- [ ] **B1. Read SmolVLA** (2 h). Read the Abstract, the Introduction and the model section of [SmolVLA](https://arxiv.org/abs/2506.01844). Answer after:
  1. How does SmolVLA stay small enough for consumer hardware?
  2. What is its action expert, and how is it trained?
  3. What data was it pretrained on, and why does that matter for your SO-101?
  4. What is asynchronous inference, and why does it help on a slow computer?
- [ ] **B2. Fine-tune SmolVLA** on your Project A dataset with LeRobot on the RTX 4080 server (3 h, plus GPU time). *Done when:* it runs on the arm.
- [ ] **B3. Quick check** (3 h). Run 20 trials and compare with your ACT result from A17.

**Week 9 (21 Dec): A richer dataset (8 h)**

- [ ] **B4. Design 3 tasks with language instructions,** such as "put the red cube in the bowl" and "put the blue cube in the bowl" (1 h). Write down which objects are held out for testing.
- [ ] **B5. Record 50 demos per task, 150 total** (6 h, can span two sessions). *Done when:* the dataset is on Hugging Face with an instruction for every episode.
- [ ] **B6. Read π0 in depth** (1 h now, finish in Week 11). Read Sections IV and V (model and training recipe) of [π0](https://arxiv.org/abs/2410.24164). Answer after:
  1. How is the action expert trained with flow matching?
  2. What is the difference between π0's pretraining and post-training phases?
  3. Which part of π0 would you freeze if you had very little data?

**Week 10 (28 Dec): Buffer week (holidays)**

Catch up on anything unfinished. If you are on track, rest.

**Week 11 (4 Jan): π0.5 (8 h + GPU time)**

- [ ] **B7. Read π0.5** (2 h). Read the Abstract, the Introduction and the method section of [π0.5](https://arxiv.org/abs/2504.16054). Answer after:
  1. What is co-training, and which data sources does π0.5 mix?
  2. How does π0.5 predict a subtask in text before producing actions?
  3. How could that subtask step inspire your Project C?
- [ ] **B8. Read LoRA** (1 h). Read Section 4 (method) of [LoRA](https://arxiv.org/abs/2106.09685). Answer after:
  1. What is the low-rank update, and which weights stay frozen?
  2. Why does it cut memory and the number of trainable parameters?
  3. Which rank and which layers will you use for π0.5, and why?
- [ ] **B9. Fine-tune π0.5 with LoRA** on the 3-task dataset (5 h, plus GPU time). Use the LeRobot π0.5 integration or [openpi](https://github.com/Physical-Intelligence/openpi). *Done when:* it runs on the arm.

**Week 12 (11 Jan): The data sweep (8 h + a lot of GPU time)**

- [ ] **B10. Train 9 models:** ACT, SmolVLA and π0.5, each at 10, 25 and 50 demos per task (4 h of your time, about 2 to 3 days of GPU time). Log every run to Weights & Biases. *Done when:* all 9 models are on the Hugging Face Hub.
- [ ] **B11. Read Open X-Embodiment** (1 h). Read the Abstract and Introduction of [Open X-Embodiment](https://arxiv.org/abs/2310.08864). Answer after:
  1. What is cross-embodiment data?
  2. Did training on data from many robots help each individual robot?
  3. Why does this matter for a small arm like yours with little data?
- [ ] **B12. Write the evaluation protocol** (3 h): positions, held-out objects, held-out instruction wordings, 10 trials per condition.

**Week 13 (18 Jan): Evaluation (10 h)**

- [ ] **B13. Run the protocol** for all 9 models (8 h, split across sessions). Log success, failure type and video for every trial.
- [ ] **B14. Results table + plot** (2 h): success vs number of demos, one line per model.

**Week 14 (25 Jan): Failure analysis (8 h)**

- [ ] **B15. Categorize failures** for each model: grasp miss, wrong object, collision, timeout (4 h). *Done when:* you have a chart of failure types per model.
- [ ] **B16. RL basics** (3 h). Watch CS285 Lecture 4 (Introduction to Reinforcement Learning) and Lecture 5 (Policy Gradients) on the [CS285 Fall 2023 page](https://rail.eecs.berkeley.edu/deeprlcourse-fa23/). Answer after:
  1. What are a Markov decision process, a reward and a return?
  2. What does the policy gradient estimate, and why is it so noisy?
  3. How would you define a reward for your pick-and-place task?
  4. Why is RL on a real robot much more expensive than imitation learning?

**Week 15 (1 Feb): Publish (8 to 10 h)**

- [ ] **B17. Project B README + blog post** (6 h): question, setup, data sweep plot, failure chart, videos, conclusions.
- [ ] **B18. Choose your Stage 3 direction** with me (1 h).

**CV line after Stage 2:** *Studied data efficiency of vision-language-action models (SmolVLA, π0.5) vs ACT on a real robot across 3 tasks and 3 data budgets; released code, datasets and models.*

**For applications:** if a deadline falls inside Stage 2, describe Project B in your SOP as ongoing work: state the question and any results so far.

### Stage 3: Project C, Research (Weeks 16 to 25, 8 Feb to 18 Apr)

Project C is where you add something new. The recommended direction is a **hierarchical planner + VLA**: a vision-language model breaks a long task ("tidy the desk") into subtasks, and your fine-tuned VLA executes each one. The question: *does this beat the VLA running end-to-end on multi-step tasks?* It builds directly on Project B and connects to your agentic-AI work.

The alternative is **post-training for reliability**, where human corrections or simple RL improve a fine-tuned VLA. It is higher risk, and we decide in step B18.

**Week 16 (8 Feb): Proposal (8 h)**

- [ ] **C1. Read 3 related papers I give you** (5 h), chosen once your direction is fixed.
- [ ] **C2. Write a 1-page proposal** (3 h): question, hypothesis, baselines, tasks, metrics. *Done when:* I have reviewed it, and ideally one researcher too (an NTUA professor or a lab member you contact).

**Weeks 17 to 18 (15 Feb): Minimal working system (16 h)**

- [ ] **C3. Build the simplest version** (12 h): VLM prompt → subtask list → VLA executes each → a success check moves to the next subtask. *Done when:* one long task works end to end at least once.
- [ ] **C4. Record 2 long-horizon test tasks,** 3 to 4 subtasks each (4 h).

**Weeks 19 to 21 (1 Mar): Main experiments (24 h + GPU time)**

- [ ] **C5. Run your method vs the Project B end-to-end VLA,** 15 trials per task (12 h).
- [ ] **C6. Ablations** (8 h): remove one part at a time (e.g. no success check, simpler prompt) to show what matters.
- [ ] **C7. Results tables, plots and failure analysis** (4 h).

**Weeks 22 to 24 (22 Mar): Write the paper (24 h)**

- [ ] **C8. Study 2 accepted workshop papers** from CoRL or RSS as templates (2 h).
- [ ] **C9. Write a 4 to 6 page paper** (18 h): introduction, related work, method, experiments, limitations. Ask me to review each section.
- [ ] **C10. Figures and a 2-minute video** (4 h).

**Week 25 (12 Apr): Release (8 h)**

- [ ] **C11. Post the paper to arXiv** and release code and data (4 h). Submit to a robotics workshop when a call for papers opens.
- [ ] **C12. Prepare a 5-minute talk** on the whole journey for interviews (4 h).

**CV line after Stage 3:** *First-author preprint: hierarchical VLM planning for long-horizon VLA manipulation, evaluated on a real robot.*

### Finish line: what your GitHub and CV will show

Admissions reviewers spend about 2 minutes on a project link. What makes a project "serious" is evidence they can check fast: real-robot videos, results with trial counts, and code that runs.

**Your GitHub repo `embodied-ai-journey` will contain**

- [ ] A top-level README with a 3-line summary, the best demo GIF, and links to each project
- [ ] One README section per project with: question, setup photo, results table, video link, lessons learned
- [ ] Training configs and evaluation scripts, so anyone can reproduce a result
- [ ] `docs/observations.md`: dated progress entries across the project

**Your Hugging Face profile will contain**

- [ ] Your datasets: Project A demos and the Project B 3-task dataset
- [ ] Your trained models, each with a model card

**Outside GitHub**

- [ ] A blog post for Project B (Hugging Face blog, Medium, or your own site)
- [ ] An arXiv preprint for Project C
- [ ] A 2-minute YouTube video covering all three projects

**On your CV,** list it as one research project entry with 3 bullets (one per stage, using the CV lines above), plus links to the repo and preprint. In your SOP, tell it as one story: *from building agentic software pipelines at PwC to building physical agents.*

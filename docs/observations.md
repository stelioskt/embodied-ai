# Observations

I keep this log in the order I encountered the work. Step IDs refer to the
[project plan](../README.md#project-plan). The [results CSV](../results/pusht.csv)
records each evaluation and points to its local rollout files.

## Setup

I set up the Windows laptop for the robot side and the Linux RTX 4080 server
for training and simulation, using the same pinned LeRobot submodule.
TorchCodec failed to load on the laptop, so I used PyAV for video decoding.
In the laptop CPU test, the 51.6M-parameter ACT policy took 49 ms median and
66 ms at p95 per forward pass with one synthetic 384 × 384 PushT image.
I still need to measure the full camera-to-command loop on the real setup.

## PushT experiments and reading

### November 16 — First Diffusion Policy runs (A9)

I started with Diffusion Policy before writing the plain behavior-cloning baseline. My first goal was to get training and evaluation working end to end.

The 200-step smoke test ran successfully, but completed 0 out of 2 episodes. I then trained for 20,000 steps and evaluated the saved checkpoint.

| Model | Episode limit | Successes | Average maximum reward |
|---|---:|---:|---:|
| Own Diffusion Policy, 20,000 training steps | 300 | 7/50 (14%) | 0.719 |
| Same checkpoint | 600 | 9/50 (18%) | 0.821 |
| Pretrained Diffusion Policy | 300 | 31/50 (62%) | 0.929 |

These numbers come from the saved evaluation files. A small copy is in [results/pusht.csv](../results/pusht.csv); the full files and videos stay in `outputs/`. The smoke-test result is from my earlier notes, rather than the saved 50-episode evaluations.

The policy learned useful pushing behavior, but was much less reliable than the pretrained model. Increasing the episode limit gave two more successes in these runs. That is not enough evidence to say that more time reliably improves performance.

Average maximum reward describes the best overlap reached during an episode. It is not the same as the fraction of episodes marked successful by the environment. I keep both measures in the table.

### November 17 — Running the pretrained checkpoint (S6)

The published `lerobot/diffusion_pusht` checkpoint used an older normalization format. I migrated it locally to the processor format expected by the installed LeRobot version, then evaluated it. The original checkpoint on the Hub was unchanged.

Both 300-step evaluations use seed 1000, 50 episodes and a batch size of 10 in the scripts. The pretrained result is a reference, rather than a controlled comparison of training methods.

### Looking at PushT (S7)

I wrote [a notebook](../notebooks/01_explore_pusht.ipynb) to inspect the dataset: images, states, actions, episode lengths and action chunks. It also plots an episode's actions over time.

The main distinction is that `observation.state` is the agent's measured position, while `action` is its commanded target position. Both have two coordinates, but they mean different things. Neither gives the T-block's pose directly.

The notebook has saved outputs. PushT contains 206 demonstrations with 25,650
frames at 10 FPS. Each image is 96 × 96 RGB, and each action contains two
target coordinates.

![Histogram of PushT demonstration durations](../results/pusht_demo_lengths.png)

![Frames from the recorded PushT demonstrations](../results/pusht_demo_frames.png)

*Example camera observations from the dataset notebook.*

![Measured pusher position and commanded target plotted over a PushT episode](../results/pusht_demo_state_action.png)

*The measured position and commanded target are recorded separately at each step.*

![Pusher trajectory, commanded targets, and their distance over time](../results/pusht_demo_path.png)

*The trajectory shows where the pusher moved and how far it was from the commanded target at each frame.*

![Four expert trajectories and target coordinate distributions across all demonstrations](../results/pusht_expert_trajectories.png)

*The notebook compares paths across four demonstrations and plots the target coordinates across the full dataset.*

### OpenVLA and π0 (S8)

I studied OpenVLA and π0 after working with Diffusion Policy. These are my notes so far; I still need to answer the plan's questions without looking them up.

OpenVLA takes an image and a language instruction and predicts action tokens. It adapts a pretrained vision-language model for robot control. Each action dimension is discretized into 256 bins. This makes actions something the language model can predict, at the cost of discretization.

π0 uses a vision-language model with an action expert. The expert is trained with flow matching to turn noise into a continuous chunk of actions. Predicting a chunk captures how actions fit together over time and avoids generating each control step separately. Continuous outputs avoid the quantization of action bins, but do not guarantee smooth control by themselves.

My PushT policy learns one task from demonstrations. These VLAs also use language and broader pretraining. They still need feedback and reliable control, which connects to the chunk-length question below.

### November 29 — Image-only behavior cloning (A2–A3)

The policy reads a single 96 × 96 RGB image and predicts one target position.
The eight-frame check reduced mean squared error on the scaled action
coordinates from 1.001 to 0.003. The saved model reloaded and ran two short
30-step trials, with 0/2 successes. This checked the training, checkpoint, and
simulator path before training on the demonstration split.

The full CPU run trained for 15 epochs on 185 demonstrations (23,036 frames)
and held out 21 demonstrations (2,614 frames). Held-out action prediction
error dropped from 0.185 to 0.026 in normalized units. The saved model
completed **0/50 trials** with a 300-step cap and seed 1000. Mean best reward
was **0.128**. In the recorded trial the pusher reached the edge of the block
and largely stalled there. Better prediction on demonstration frames did
not translate into success when the policy controlled the simulator.

The Diffusion run used the same episode cap, count, seed, and batch size.
BC sees a single image, while Diffusion also receives measured pusher
position and predicts an action sequence. The scores compare these two
configurations together with their different training budgets.

### ACT on PushT (A7)

ACT uses an image and the measured pusher position to predict 100 future
targets at a time. This run uses LeRobot's default ACT configuration, which
executes up to 100 targets between predictions. Its image encoder starts from
ImageNet weights. The 200-step smoke test on the RTX 4080 saved a checkpoint
and ran two PushT trials, with 0/2 successes. The full run trained for 20,000
steps on all 206 demonstrations with a training batch size of 8. The final
checkpoint completed the standalone 50-trial evaluation. Its best individual
rollout reached a reward of 0.933, and the simulator recorded it as a failure.

### Behavior-cloning data sweep (A4)

I retrained all three image-only BC models on the RTX 4080 for 15 epochs
each. The training subsets share a seeded episode order, so each larger
subset contains the smaller one. All runs held out the same 21 episodes.
Evaluation used 50 trials, a 300-step cap, and seed 1000.

| Share of training pool | Demonstrations | Training frames | Successes | Mean best reward |
|---|---:|---:|---:|---:|
| 10% | 19 | 2,359 | 0/50 | 0.057 |
| 50% | 93 | 11,594 | 0/50 | 0.091 |
| 100% | 185 | 23,036 | 0/50 | 0.103 |

With more demonstrations, BC got closer to completing the task on average.
Every model still finished zero trials. This was one training seed at a fixed
number of passes through the data, so the larger subsets also received more
optimizer updates. The earlier full-data baseline ran separately on CPU.
![Mean best rollout reward for BC trained on 19, 93, and 185 demonstrations](../results/bc_data_sweep.png)

### First simulation comparison (A10)

Each row uses 50 trials, a 300-step cap, seed 1000, and an evaluation batch
size of 10.

| Policy | Inputs | Training budget | Successes | Mean best reward |
|---|---|---|---:|---:|
| Behavior cloning | Single image | 15 epochs, 185 demonstrations | 0/50 | 0.128 |
| ACT | Image and pusher position | 20,000 steps, 206 demonstrations | 0/50 | 0.332 |
| Diffusion Policy | Recent images and pusher positions | 20,000 steps, 206 demonstrations | 7/50 | 0.719 |
| Pretrained Diffusion reference | Recent images and pusher positions | Published checkpoint | 31/50 | 0.929 |

ACT got closer to the goal on average than image-only BC. The policies had
different inputs, training budgets, and replanning intervals, so this
comparison measures the configurations as run.

### What I noticed in the videos

The policy sometimes appeared to line up the T-block and then pushed it away again. I need to compare those frames with the environment's success signal: visually close alignment may still fall short of its threshold.

I compared the checkpoint configurations:

| Setting | Own policy | Pretrained policy |
|---|---:|---:|
| Prediction horizon | 64 | 16 |
| Actions executed per chunk | 32 | 8 |
| Observation steps | 2 | 2 |

My policy executes more actions before making a new prediction. The two
checkpoints also differ in training and prediction horizon, so I tested the
execution interval separately.

### Replanning with the same Diffusion checkpoint

I evaluated the 20,000-step checkpoint twice with the same 64-step prediction
horizon, 50 starting seeds, and 300-step limit.

| Actions before replanning | Successes | Mean best reward |
|---|---:|---:|
| 32 | 7/50 | 0.679 |
| 8 | 9/50 | 0.829 |

With the shorter interval, six starts went from failure to success and four
went from success to failure. The policy reached closer alignment on average,
with a net gain of two successes on these 50 starts. The fresh 32-action run
matched the historical success count and had a different mean best reward.
The table uses both fresh runs.

## Week 1 reflection and knowledge check

The PushT experiments made the difference between learning from examples and
controlling a robot concrete. Demonstrations show the controller what a person
did. During evaluation, each command changes what the controller will see
next, including when it makes a mistake. The image-only model learned to
predict actions on held-out demonstrations, yet completed 0 of 50 trials.

The dataset also made the difference between a measurement and a command
clear. A frame records where the pusher is and where the demonstrator asks it
to go. A complete episode preserves the order of those observations and
actions. The simulator shows what happens when a trained model supplies the
commands itself.

The first Diffusion Policy completed 7 of 50 trials. The later replanning
experiment held the checkpoint fixed and changed how many commands it
executed before making a fresh prediction. The shorter interval yielded two
more successes on those starts. I would carry the same experiment design
into real-robot work by fixing the task and evaluation conditions before
changing a policy setting. [PushT results](../results/pusht.csv)

### S9 knowledge check

Answer these five questions without the notebook or reading notes.

1. What is an observation, an action, and an episode in PushT? What two different things do the two-coordinate fields describe?
2. How does behavior cloning learn from demonstrations? How can prediction error improve on held-out demonstrations while rollout success stays at zero?
3. What would DAgger collect after the learned policy moves the robot into unfamiliar situations? What makes that harder with a human demonstrator?
4. Why did the pretrained S6 checkpoint require conversion, and how do the simulator's success count and mean best reward answer different questions?
5. What does OpenVLA predict, what does π0's action expert predict, and what practical difference does that make to robot control?

Use the [reading notes](papers.md#reading-notes) and the experiments above after attempting the questions.

## Ordered the SO-101 hardware (A1)

I ordered the SO-101 Pro electronics kit from Seeed Studio’s German warehouse
and the OV2720 wrist camera from Eckstein. I’ll reuse my Thronmax StreamGo as
the fixed scene camera and print the frames in PLA on my Ender 3 V2.
The runbook records the parts, delivered price references, and setup procedure.
Assembly, calibration, and physical rollouts are still to be recorded.
[SO-101 runbook](so101.md)

# Observations

## Stage 0: Setup and first checks

I use the Windows laptop for the robot side and the RTX 4080 server for training and simulation. LeRobot is installed from `third_party/lerobot`.

### Looking at PushT (S7)

I wrote [a notebook](../notebooks/01_explore_pusht.ipynb) to inspect the dataset: images, states, actions, episode lengths and action chunks. It also plots an episode's actions over time.

The main distinction is that `observation.state` is the agent's measured position, while `action` is its commanded target position. Both have two coordinates, but they mean different things. Neither gives the T-block's pose directly.

The notebook has no saved outputs yet. I still need to run it from start to finish, save the outputs and record the image shape, action dimension and FPS here before calling S7 complete.

### OpenVLA and π0 (S8)

I studied OpenVLA and π0 after working with Diffusion Policy. These are my notes so far; I still need to answer the plan's questions without looking them up.

OpenVLA takes an image and a language instruction and predicts action tokens. It adapts a pretrained vision-language model for robot control. Each action dimension is discretized into 256 bins. This makes actions something the language model can predict, at the cost of discretization.

π0 uses a vision-language model with an action expert. The expert is trained with flow matching to turn noise into a continuous chunk of actions. Predicting a chunk captures how actions fit together over time and avoids generating each control step separately. Continuous outputs avoid the quantization of action bins, but do not guarantee smooth control by themselves.

My PushT policy learns one task from demonstrations. These VLAs also use language and broader pretraining. They still need feedback and reliable control, which connects to the chunk-length question below.

## Project A: Imitation learning

### First Diffusion Policy runs (A9)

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

### What I noticed in the videos

The policy sometimes appeared to line up the T-block and then pushed it away again. I need to compare those frames with the environment's success signal: visually close alignment may still fall short of its threshold.

I compared the checkpoint configurations:

| Setting | Own policy | Pretrained policy |
|---|---:|---:|
| Prediction horizon | 64 | 16 |
| Actions executed per chunk | 32 | 8 |
| Observation steps | 2 | 2 |

My policy executes more actions before making a new prediction. This might make corrections slower, but I have not tested that explanation. The checkpoints also differ in training, so this comparison does not isolate the effect of chunk length.

### Running the pretrained checkpoint (S6)

The published `lerobot/diffusion_pusht` checkpoint used an older normalization format. I migrated it locally to the processor format expected by the installed LeRobot version, then evaluated it. The original checkpoint on the Hub was unchanged.

Both 300-step evaluations use seed 1000, 50 episodes and a batch size of 10 in the scripts. The pretrained result is a reference, rather than a controlled comparison of training methods.

### What is still missing

- A2–A3: write a small CNN + MLP behavior-cloning policy, train it and evaluate 50 episodes.
- A4: train BC with 10%, 50% and 100% of the demonstration episodes and plot the results.
- A5/A7: answer the ACT reading questions, then train and evaluate ACT.
- A8: answer the Diffusion Policy reading questions.
- A10: compare BC, ACT and Diffusion Policy with the same evaluation settings, recording any input or training differences.
- S9: write a short reflection and do the knowledge check.

Hardware ordering and assembly are not recorded here yet.

### Next experiment

I want to complete the BC baseline next: one saved model, a 50-episode result and a rollout video. After ACT, I will have the first comparison table.

Then I can return to the Diffusion Policy questions: does more training help, and does executing fewer actions before replanning help? I will change one setting at a time and keep the evaluation seeds and episode limit fixed.

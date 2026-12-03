# Papers and reading notes

Start with ACT and Diffusion Policy for the imitation-learning baselines.
Read OpenVLA and π0 for two ways of generating robot actions from a language
instruction. Read SmolVLA before fine-tuning on the SO-101 dataset, then use
π0.5, LoRA, and Open X-Embodiment for the wider Project B study.

## Reading list

| Source | What exactly | Used in |
| --- | --- | --- |
| [Hugging Face Robotics Course](https://huggingface.co/learn/robotics-course/en/unit0/1) | Units 0 and 1 | S1 |
| [Berkeley CS285, Fall 2023](https://rail.eecs.berkeley.edu/deeprlcourse-fa23/) | Lecture 2; later Lectures 4 and 5 | S2, B16 |
| [Modern Robotics videos](https://hades.mech.northwestern.edu/index.php/Modern_Robotics_Videos) and [free book](https://hades.mech.northwestern.edu/index.php/Modern_Robotics) | Sections 3.2.1, 3.3.1, 4.1 only | A12 |
| [LeRobot installation](https://huggingface.co/docs/lerobot/installation) | Full guide | S4 |
| [LeRobot SO-101 guide](https://huggingface.co/docs/lerobot/en/so101) | Full guide | A11, A13 to A16 |
| [SO-ARM100 / SO-101 parts list](https://github.com/TheRobotStudio/SO-ARM100) | Bill of materials | A1 |
| [Pretrained Diffusion Policy for PushT](https://huggingface.co/lerobot/diffusion_pusht) | Model | S6 |
| [PushT dataset](https://huggingface.co/datasets/lerobot/pusht) | Dataset | S7, A2 to A10 |
| [ACT (Zhao et al., 2023)](https://arxiv.org/abs/2304.13705) | Section IV; skim III | A5 |
| [Diffusion Policy (Chi et al., 2023)](https://arxiv.org/abs/2303.04137) | Sections 1 to 3 | A8 |
| [OpenVLA (Kim et al., 2024)](https://arxiv.org/abs/2406.09246) | Abstract, Sections 1 and 3 | S8 |
| [π0 (Physical Intelligence, 2024)](https://arxiv.org/abs/2410.24164) | Abstract, Section I and IV; later IV and V | S8, B6 |
| [π0.5 (Physical Intelligence, 2025)](https://arxiv.org/abs/2504.16054) | Abstract, Introduction, method | B7, B9 |
| [openpi (π0 / π0.5 code)](https://github.com/Physical-Intelligence/openpi) | Code | B9 |
| [SmolVLA (2025)](https://arxiv.org/abs/2506.01844) | Abstract, Introduction, model section | B1, B2 |
| [LoRA (Hu et al., 2021)](https://arxiv.org/abs/2106.09685) | Section 4 | B8 |
| [Open X-Embodiment (2023)](https://arxiv.org/abs/2310.08864) | Abstract, Introduction | B11 |

## Optional reinforcement learning

- [Spinning Up PPO](https://spinningup.openai.com/en/latest/algorithms/ppo.html) covers the PPO objective and update loop for R2.
- [Residual Policy Learning](https://arxiv.org/abs/1812.06298) describes learning corrections to an existing controller for R3.

## Reading notes

### S8 OpenVLA and π0

- **OpenVLA.** It adapts the Prismatic-7B vision-language model to predict robot actions from an image and a task instruction. Each continuous action coordinate is assigned to one of 256 bins. Each bin maps to a token the language model can predict, which is decoded back into a number. [OpenVLA, Section 3](https://arxiv.org/html/2406.09246#S3)
- **π0.** A specialized action expert uses visual and language context and the robot's measured state to turn noise into a continuous action sequence using flow matching. It learns a direction of change and follows that direction repeatedly to form a chunk. A chunk can capture how consecutive motions fit together. Continuous coordinates avoid the rounding imposed by bins, while smoothness and speed also depend on the policy, inference time, and execution loop. [π0, Section IV](https://arxiv.org/html/2410.24164#S4)

### A5 Action Chunking with Transformers

1. **Why predict a chunk?** Predicting several upcoming targets together helps the model learn coordinated movements and reduces how often it has to make a fresh decision from an observation affected by earlier errors. A long interval between predictions gives the robot fewer opportunities to react to unexpected changes.
2. **What does temporal ensembling do?** Make overlapping predictions and average the targets that refer to the same instant. This can smooth the handoff between predictions. The original ACT weighting gives older predictions more weight as the coefficient increases above zero.
3. **Why use a conditional variational autoencoder?** A latent variable can represent differences in how demonstrations perform the same task. During training the encoder sees the demonstrated action chunk, and the decoder learns to reconstruct it conditioned on the observation and latent. The standard test-time procedure uses the zero latent.
4. **What would I change first if motion were jerky?** For step changes where one predicted sequence hands off to the next, I would try temporal ensembling with `n_action_steps=1` and `temporal_ensemble_coeff=0.01` as a starting point. The pinned LeRobot implementation requires one executed action per prediction when ensembling. Our PushT ACT run used ensembling off and up to 100 executed actions per prediction. That setting is a testable hypothesis about handoff behavior.

[ACT, Section IV and ablations](https://arxiv.org/html/2304.13705)

### A8 Diffusion Policy

1. **How does denoising produce actions?** In training, add noise to demonstrated action sequences and teach a model to estimate the noise from the corrupted sequence and robot observations. At inference, start with noise and repeatedly apply that estimate to build an action sequence that fits the observation.
2. **Why can it handle multiple strategies?** If two demonstrations make plausible left and right moves from the same situation, a single squared-error prediction can land between them. Denoising can sample either plausible route from the learned distribution.
3. **Why execute only part of a prediction?** Predicting several actions lets the policy plan a coherent movement. Executing a prefix gives the robot a chance to respond to what happened before it commits to the rest. In our PushT run, the same 64-step checkpoint yielded 7/50 successes at a 32-action interval and 9/50 at an 8-action interval.
4. **Why choose convolution or a transformer?** The paper describes the temporal CNN as easier to tune across tasks. The time-series transformer can better capture rapid action changes that the CNN tends to smooth out, with greater sensitivity to architecture and tuning.

[Diffusion Policy, Sections 1–3](https://arxiv.org/html/2303.04137v5)

### A12 Frames and forward kinematics

- A **rotation matrix** describes the orientation of one frame relative to another. Its columns are perpendicular unit vectors, so multiplication by its transpose reverses the rotation.
- A **homogeneous transformation** combines a rotation and a translation. Its upper-left block is the rotation, its upper-right column is the position of the frame origin, and its bottom row is `[0, 0, 0, 1]`. Multiplying transforms chains poses across frames.
- **Forward kinematics** computes the gripper pose from joint positions. With the space-frame product of exponentials, compose each joint's motion in order and multiply by the gripper pose at the home configuration. [Modern Robotics, Sections 3.2.1, 3.3.1, and 4.1](https://hades.mech.northwestern.edu/index.php/Modern_Robotics)
- The pinned SO-101 follower interface uses **joint-space targets**. Each motor receives its own position command. An end-effector-space controller would instead request a gripper pose and require inverse kinematics or another controller to turn that pose into joint commands. Confirm the `.pos` action fields in the first recorded episodes. [Pinned follower implementation](../third_party/lerobot/src/lerobot/robots/so_follower/so_follower.py)

"""Trains the CPU by PPO self-play against headless Godot runners (docs/specs/trained-cpu.md).

    uv run train.py --run casper1            # start, or resume if runs/casper1/latest.pt exists
    Ctrl+C                                   # saves latest.pt and stops the runners

In every match P1 is the learner; P2 is the learner too (self-play) or a frozen snapshot from the
opponent pool. Only the learner's experience is trained on.
"""
import argparse
import csv
import os
import signal
import time
from collections import deque

import numpy as np
import torch

import config
import rewards
from godot_env import GodotVecEnv
from model import ActorCritic
from pool import OpponentPool

DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
DUMMY = -1


class Trainer:
    def __init__(self, run: str, workers: int, matches: int, port: int, phase: int):
        self.run_dir = config.RUNS_DIR / run
        (self.run_dir / "pool").mkdir(parents=True, exist_ok=True)
        self.model = ActorCritic().to(DEVICE)
        self.optimizer = torch.optim.Adam(self.model.parameters(), lr=config.LEARNING_RATE, eps=1e-5)
        self.pool = OpponentPool(self.run_dir / "pool", DEVICE)
        self.update = 0
        self.total_steps = 0
        self.phase = phase
        self.rng = np.random.default_rng()
        self._load()
        if len(self.pool) == 0:
            self.pool.add(self.model, self.update)
        self.env = GodotVecEnv(workers=workers, matches=matches, port=port,
                               seed=int(time.time()) % 100000, log_dir=str(self.run_dir))
        self.n = self.env.n
        self.n_matches = self.n // 2
        # Per match: None = self-play, DUMMY = the do-nothing dummy, else the pool snapshot playing P2.
        self.opponent: list[int | None] = [None] * self.n_matches
        self.stop = False
        self.recent = deque(maxlen=400)  # finished-episode stats
        # Per match: the roster indices of P1's and P2's characters this episode.
        self.playing = [(config.CASPER, config.CASPER)] * self.n_matches
        # Per character: recent results of the learner playing it (P1 and self-play P2).
        self.by_character: dict[int, deque] = {}

    # ---- saving -------------------------------------------------------------------------------
    def _load(self) -> None:
        path = self.run_dir / "latest.pt"
        if not path.exists():
            return
        state = torch.load(path, map_location=DEVICE, weights_only=False)
        self.model.load_state_dict(state["model"])
        if "optimizer" in state:  # (a migrated run starts with a fresh optimiser)
            self.optimizer.load_state_dict(state["optimizer"])
        self.update = state["update"]
        self.total_steps = state["total_steps"]
        self.pool.load_state(state["pool"])
        if "rng" in state:
            self.rng.bit_generator.state = state["rng"]
        print(f"resumed {path} at update {self.update}, {self.total_steps:,} steps, "
              f"pool {len(self.pool)}", flush=True)

    def save(self) -> None:
        state = {"model": self.model.state_dict(), "optimizer": self.optimizer.state_dict(),
                 "update": self.update, "total_steps": self.total_steps,
                 "pool": self.pool.state(), "rng": self.rng.bit_generator.state}
        tmp = self.run_dir / "latest.pt.tmp"
        torch.save(state, tmp)
        os.replace(tmp, self.run_dir / "latest.pt")

    # ---- acting -------------------------------------------------------------------------------
    def _characters(self) -> np.ndarray:
        chars = config.CURRICULUM[min(self.phase, len(config.CURRICULUM) - 1)]["characters"]
        return self.rng.choice(chars, size=self.n)

    def _pick_opponent(self) -> int | None:
        roll = self.rng.random()
        if roll < config.SELF_PLAY_FRACTION:
            return None
        if roll < config.SELF_PLAY_FRACTION + config.DUMMY_FRACTION:
            return DUMMY
        return self.pool.sample(self.rng)

    def _learner_mask(self) -> np.ndarray:
        mask = np.ones(self.n, dtype=bool)
        for m, opp in enumerate(self.opponent):
            if opp is not None:
                mask[2 * m + 1] = False
        return mask

    @torch.no_grad()
    def _act(self, obs_t: torch.Tensor, mask: np.ndarray):
        logits = self.model.logits(obs_t)
        dist = torch.distributions.Categorical(logits=logits)
        actions = dist.sample()
        logp = dist.log_prob(actions)
        values = self.model.value(obs_t)
        # Pool opponents act with their own frozen actors.
        by_snapshot: dict[int, list[int]] = {}
        for m, opp in enumerate(self.opponent):
            if opp is not None:
                by_snapshot.setdefault(opp, []).append(2 * m + 1)
        for snap, idx in by_snapshot.items():
            idx_t = torch.as_tensor(idx, device=DEVICE)
            if snap == DUMMY:
                actions[idx_t] = 0
                continue
            opp_logits = self.pool.actor(snap)(obs_t[idx_t])
            actions[idx_t] = torch.distributions.Categorical(logits=opp_logits).sample()
        return actions, logp, values

    # ---- training -----------------------------------------------------------------------------
    def train(self, max_updates: int | None) -> None:
        obs, info = self.env.start()
        prev = rewards.start_info(self.n)
        ep_ticks = np.zeros(self.n_matches)
        ep_kos = np.zeros(self.n)
        ep_lost = np.zeros(self.n)
        for m in range(self.n_matches):
            self.opponent[m] = self._pick_opponent()
        T = config.ROLLOUT_STEPS
        log_path = self.run_dir / "log.csv"
        new_log = not log_path.exists()
        log_file = open(log_path, "a", newline="")
        log = csv.writer(log_file)
        if new_log:
            log.writerow(["update", "steps", "sps", "episodes", "ep_ticks", "win_vs_pool",
                          "self_play_p1_win", "kos_per_ep", "stocks_lost_per_ep", "timeouts",
                          "entropy", "value_loss", "pool"])
        try:
            while not self.stop and (max_updates is None or self.update < max_updates):
                started = time.time()
                buf_obs = torch.zeros((T, self.n, config.OBS_SIZE), device=DEVICE)
                buf_act = torch.zeros((T, self.n), dtype=torch.long, device=DEVICE)
                buf_logp = torch.zeros((T, self.n), device=DEVICE)
                buf_val = torch.zeros((T, self.n), device=DEVICE)
                buf_rew = torch.zeros((T, self.n), device=DEVICE)
                buf_done = torch.zeros((T, self.n), device=DEVICE)
                buf_mask = torch.zeros((T, self.n), dtype=torch.bool, device=DEVICE)
                for t in range(T):
                    obs_t = torch.as_tensor(obs, device=DEVICE)
                    mask = self._learner_mask()
                    actions, logp, values = self._act(obs_t, mask)
                    chars = self._characters()
                    obs, info = self.env.step(actions.cpu().numpy(), chars)
                    reward, stats = rewards.compute(prev, info)
                    prev = rewards.next_prev(info)
                    buf_obs[t] = obs_t
                    buf_act[t] = actions
                    buf_logp[t] = logp
                    buf_val[t] = values
                    buf_rew[t] = torch.as_tensor(reward, device=DEVICE)
                    buf_done[t] = torch.as_tensor(stats["done"], device=DEVICE, dtype=torch.float32)
                    buf_mask[t] = torch.as_tensor(mask, device=DEVICE)
                    ep_kos += stats["kos"]
                    ep_lost += stats["lost"]
                    for m in range(self.n_matches):
                        if not stats["done"][2 * m]:
                            continue
                        self.recent.append({
                            "ticks": info[2 * m, 7], "result": stats["result"][2 * m],
                            "pool": self.opponent[m], "timeout": bool(stats["timeout"][2 * m]),
                            "kos": ep_kos[2 * m], "lost": ep_lost[2 * m],
                        })
                        sides = [0] if self.opponent[m] is not None else [0, 1]
                        for p in sides:
                            c = self.playing[m][p]
                            self.by_character.setdefault(c, deque(maxlen=200)).append(
                                (stats["result"][2 * m + p], info[2 * m + p, 7]))
                        self.playing[m] = (int(chars[2 * m]), int(chars[2 * m + 1]))
                        if self.opponent[m] is not None and self.opponent[m] != DUMMY:
                            self.pool.record(self.opponent[m], stats["result"][2 * m])
                        ep_kos[2 * m:2 * m + 2] = 0
                        ep_lost[2 * m:2 * m + 2] = 0
                        self.opponent[m] = self._pick_opponent()
                    if self.stop:
                        break
                if self.stop:
                    break
                self.total_steps += int(buf_mask.sum().item())
                with torch.no_grad():
                    next_val = self.model.value(torch.as_tensor(obs, device=DEVICE))
                losses = self._ppo(buf_obs, buf_act, buf_logp, buf_val, buf_rew, buf_done,
                                   buf_mask, next_val)
                self.update += 1
                sps = T * self.n / (time.time() - started)
                row = self._log_row(sps, losses)
                log.writerow(row)
                log_file.flush()
                print("upd {} | steps {:,} | {:.0f} sps | eps {} | len {:.0f} | win/pool {:.2f} | "
                      "kos {:.2f} lost {:.2f} | timeouts {:.2f} | ent {:.2f}".format(
                          row[0], row[1], row[2], row[3], row[4], row[5], row[7], row[8],
                          row[9], row[10]), flush=True)
                if self.update % config.POOL_EVERY == 0:
                    self.pool.add(self.model, self.update)
                    self._log_characters()
                if self.update % config.SAVE_EVERY == 0:
                    self.save()
        finally:
            print("saving and stopping runners...", flush=True)
            self.save()
            log_file.close()
            self.env.close()

    def _ppo(self, obs, act, old_logp, val, rew, done, mask, next_val) -> dict:
        T, n = rew.shape
        adv = torch.zeros_like(rew)
        last = torch.zeros(n, device=DEVICE)
        for t in reversed(range(T)):
            nv = next_val if t == T - 1 else val[t + 1]
            nonterminal = 1.0 - done[t]
            delta = rew[t] + config.GAMMA * nv * nonterminal - val[t]
            last = delta + config.GAMMA * config.GAE_LAMBDA * nonterminal * last
            adv[t] = last
        ret = adv + val
        sel = mask.reshape(-1)
        b_obs = obs.reshape(-1, obs.shape[-1])[sel]
        b_act = act.reshape(-1)[sel]
        b_logp = old_logp.reshape(-1)[sel]
        b_adv = adv.reshape(-1)[sel]
        b_ret = ret.reshape(-1)[sel]
        b_adv = (b_adv - b_adv.mean()) / (b_adv.std() + 1e-8)
        size = b_obs.shape[0]
        mb = max(size // config.MINIBATCHES, 1)
        ent_sum, vl_sum, count = 0.0, 0.0, 0
        for _ in range(config.EPOCHS):
            perm = torch.randperm(size, device=DEVICE)
            for start in range(0, size, mb):
                idx = perm[start:start + mb]
                logits = self.model.logits(b_obs[idx])
                dist = torch.distributions.Categorical(logits=logits)
                logp = dist.log_prob(b_act[idx])
                ratio = torch.exp(logp - b_logp[idx])
                pg = -torch.min(ratio * b_adv[idx],
                                torch.clamp(ratio, 1 - config.CLIP, 1 + config.CLIP) * b_adv[idx]).mean()
                v_loss = ((self.model.value(b_obs[idx]) - b_ret[idx]) ** 2).mean()
                entropy = dist.entropy().mean()
                loss = pg + config.VALUE_COEF * v_loss - config.ENTROPY_COEF * entropy
                self.optimizer.zero_grad()
                loss.backward()
                torch.nn.utils.clip_grad_norm_(self.model.parameters(), config.MAX_GRAD_NORM)
                self.optimizer.step()
                ent_sum += entropy.item()
                vl_sum += v_loss.item()
                count += 1
        return {"entropy": ent_sum / count, "value_loss": vl_sum / count}

    def _log_characters(self) -> None:
        """characters.csv: per character, the learner's recent win rate and match length."""
        path = self.run_dir / "characters.csv"
        new = not path.exists()
        with open(path, "a", newline="") as f:
            w = csv.writer(f)
            if new:
                w.writerow(["update", "character", "games", "win_rate", "loss_rate", "ep_ticks"])
            for c in sorted(self.by_character):
                games = list(self.by_character[c])
                w.writerow([self.update, config.ROSTER[c], len(games),
                            round(float(np.mean([r > 0.5 for r, _ in games])), 3),
                            round(float(np.mean([r < -0.5 for r, _ in games])), 3),
                            round(float(np.mean([t for _, t in games])), 1)])

    def _log_row(self, sps: float, losses: dict) -> list:
        eps = list(self.recent)
        vs_pool = [e["result"] for e in eps if e["pool"] is not None and e["pool"] != DUMMY]
        self_play = [e["result"] for e in eps if e["pool"] is None]
        mean = lambda xs: float(np.mean(xs)) if xs else float("nan")  # noqa: E731
        return [self.update, self.total_steps, round(sps), len(eps),
                round(mean([e["ticks"] for e in eps]), 1),
                round(mean([1.0 if r > 0 else 0.0 for r in vs_pool]), 3),
                round(mean([1.0 if r > 0 else 0.0 for r in self_play]), 3),
                round(mean([e["kos"] for e in eps]), 2), round(mean([e["lost"] for e in eps]), 2),
                round(mean([1.0 if e["timeout"] else 0.0 for e in eps]), 3),
                round(losses["entropy"], 3), round(losses["value_loss"], 4), len(self.pool)]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run", default="casper1")
    parser.add_argument("--workers", type=int, default=config.WORKERS)
    parser.add_argument("--matches", type=int, default=config.MATCHES_PER_WORKER)
    parser.add_argument("--port", type=int, default=config.BASE_PORT)
    parser.add_argument("--phase", type=int, default=0, help="curriculum phase (config.CURRICULUM)")
    parser.add_argument("--updates", type=int, default=None, help="stop after this many updates")
    args = parser.parse_args()
    trainer = Trainer(args.run, args.workers, args.matches, args.port, args.phase)

    first_stop = [0.0]

    def _stop(_sig, _frame):
        # `uv run` forwards the terminal's Ctrl+C, so one press can arrive twice: a second
        # signal only counts more than a second after the first.
        if trainer.stop:
            if time.time() - first_stop[0] > 1.0:
                raise KeyboardInterrupt
            return
        first_stop[0] = time.time()
        print("\nstopping after this step (Ctrl+C again to stop at once)...", flush=True)
        trainer.stop = True

    signal.signal(signal.SIGINT, _stop)
    signal.signal(signal.SIGTERM, _stop)
    trainer.train(args.updates)


if __name__ == "__main__":
    main()

"""Balance report from the training matches (docs/specs/trained-cpu.md#balance-report).

    uv run balance.py --run all1 [--last 3000] [--out report.md]

Reads runs/<run>/stats_*.jsonl (one line per finished match, written by the runners) and reports,
per character, win rate with a 95% interval and, per move, how often it's used, hits, its damage
and KOs. Flags characters whose interval lies clearly above or below 50 %, and moves far above or
below the typical move of the same kind.

Caveat: this is the CPU's play. A character can look weak because the network hasn't learned it
well yet, not only because it is weak. Compare reports over time.
"""
import argparse
import glob
import json
import math
import os
from collections import defaultdict

import numpy as np

import config

# Rows for the move tables; anything else (an ability's phase) is listed after these.
MOVE_ORDER = ["jab", "side_tilt", "up_tilt", "down_tilt", "neutral_air", "forward_air", "back_air",
              "up_air", "down_air", "neutral_special", "side_special", "up_special", "down_special"]
MIN_GAMES = 30
MIN_USES = 50
# A move is flagged when its KO count would happen with less than this chance at the typical rate.
P_FLAG = 0.01


def poisson_cdf(k: int, lam: float) -> float:
    """P(X <= k) for X ~ Poisson(lam)."""
    term = math.exp(-lam)
    total = term
    for i in range(1, k + 1):
        term *= lam / i
        total += term
    return min(total, 1.0)


def poisson_sf(k: int, lam: float) -> float:
    """P(X >= k)."""
    return 1.0 - poisson_cdf(k - 1, lam) if k > 0 else 1.0


def wilson(wins: float, n: int, z: float = 1.96) -> tuple[float, float]:
    if n == 0:
        return 0.0, 1.0
    p = wins / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return c - h, c + h


def load(run: str, last: int) -> list[dict]:
    rows = []
    for path in glob.glob(str(config.RUNS_DIR / run / "stats_*.jsonl")):
        with open(path) as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        rows.append(json.loads(line))
                    except json.JSONDecodeError:
                        pass  # a line being written right now
    rows.sort(key=lambda r: r["time"])
    return rows[-last:]


def report(rows: list[dict]) -> str:
    games = defaultdict(int)
    wins = defaultdict(float)
    sds = defaultdict(int)
    dealt = defaultdict(float)
    matchup = defaultdict(lambda: [0.0, 0])
    moves = defaultdict(lambda: np.zeros(4))  # (character, move) -> uses, hits, damage, kos
    kos_by_char = defaultdict(int)
    # All damage (hits, burns, acid…), from records that have it.
    taken_all = defaultdict(float)
    dealt_all = defaultdict(float)
    games_all = defaultdict(int)
    for r in rows:
        a, b = r["characters"]
        for p, (me, other) in enumerate([(a, b), (b, a)]):
            games[me] += 1
            score = 0.5 if r["winner"] == -1 else (1.0 if r["winner"] == p else 0.0)
            wins[me] += score
            sds[me] += r["self_destructs"][p]
            if "damage_taken" in r:
                games_all[me] += 1
                taken_all[me] += r["damage_taken"][p]
                dealt_all[me] += r["damage_taken"][1 - p]
            mu = matchup[(me, other)]
            mu[0] += score
            mu[1] += 1
            for move, vals in r["moves"][p].items():
                moves[(me, move)] += np.array(vals, dtype=float)
                dealt[me] += vals[2]
                kos_by_char[me] += vals[3]

    out = [f"# Balance report\n\n{len(rows)} matches (the most recent). Win rate counts a draw or "
           "timeout as half a win. **strong**/**weak**: the 95 % interval lies above/below 50 %.\n",
           "Caveat: this measures the CPU playing each character. A character can look weak because "
           "the network plays it badly so far, not only because it is weak.\n"]

    out.append("## Characters\n")
    out.append("| Character | Games | Win rate | 95 % interval | Verdict | Damage from hits / game | KOs / game | Self-destructs / game | All damage dealt / taken per game |")
    out.append("|---|---|---|---|---|---|---|---|---|")
    order = sorted(games, key=lambda c: -wins[c] / games[c])

    def all_dmg(c: str) -> str:
        m = games_all[c]
        return f"{dealt_all[c] / m:.0f} / {taken_all[c] / m:.0f} %" if m else "—"
    for c in order:
        n = games[c]
        lo, hi = wilson(wins[c], n)
        verdict = "—" if n < MIN_GAMES else ("**strong**" if lo > 0.5 else "**weak**" if hi < 0.5 else "ok")
        out.append(f"| {c} | {n} | {wins[c] / n:.0%} | {lo:.0%}–{hi:.0%} | {verdict} | "
                   f"{dealt[c] / n:.0f} % | {kos_by_char[c] / n:.2f} | {sds[c] / n:.2f} | {all_dmg(c)} |")

    out.append("\n## Matchups\n\nRow character's win rate against the column character "
               f"(blank: fewer than 10 games).\n")
    chars = order
    out.append("| vs | " + " | ".join(c[:6] for c in chars) + " |")
    out.append("|---|" + "---|" * len(chars))
    for c in chars:
        cells = []
        for o in chars:
            w, n = matchup[(c, o)]
            cells.append(f"{w / n:.0%}" if n >= 10 else "")
        out.append(f"| {c} | " + " | ".join(cells) + " |")

    # Moves: compare each move with the same slot across characters (ability phases by themselves).
    out.append("\n## Moves\n\nPer move: uses per game, hit rate (hits / uses), damage per hit, KOs per 100 "
               "uses, and its share of the character's KOs. **high**/**low**: it gets clearly more / fewer "
               "KOs than the typical (median) character's same move would in as many uses "
               f"(at least 2× / at most ½, and a Poisson test p < {P_FLAG}; at least {MIN_USES} uses). The "
               "specials are different moves per character, so for them this compares very "
               "different things: read it as 'this special KOs a lot / never KOs'.\n")
    per_slot = defaultdict(list)
    for (c, m), v in moves.items():
        if v[0] >= MIN_USES:
            per_slot[m].append(v[3] / v[0] * 100)
    median = {m: float(np.median(xs)) for m, xs in per_slot.items() if len(xs) >= 3}
    flagged = []
    for c in order:
        out.append(f"\n### {c}\n")
        out.append("| Move | Uses / game | Hit rate | Damage / hit | KOs / 100 uses | Share of KOs | |")
        out.append("|---|---|---|---|---|---|---|")
        names = [m for m in MOVE_ORDER if (c, m) in moves] + \
            sorted(m for (cc, m) in moves if cc == c and m not in MOVE_ORDER)
        for m in names:
            uses, hits, dmg, kos = moves[(c, m)]
            if uses == 0 and hits == 0:
                continue
            ko_rate = kos / uses * 100 if uses else float("nan")
            note = ""
            if uses >= MIN_USES and m in median:
                expected = median[m] / 100 * uses
                if kos >= 5 and kos >= 2 * expected and poisson_sf(int(kos), expected) < P_FLAG:
                    note = "**high**"
                elif hits > 0 and expected >= 5 and kos <= expected / 2 and poisson_cdf(int(kos), expected) < P_FLAG:
                    note = "**low**"
            if note:
                flagged.append(f"{c} {m}: {int(kos)} KOs in {int(uses)} uses = {ko_rate:.1f} / 100 "
                               f"(typical {median[m]:.1f}) — {note}")
            hit_rate = f"{hits / uses:.0%}" if uses else "—"
            per_hit = f"{dmg / hits:.1f} %" if hits else "—"
            share = f"{kos / kos_by_char[c]:.0%}" if kos_by_char[c] else "—"
            out.append(f"| {m} | {uses / games[c]:.1f} | {hit_rate} | {per_hit} | "
                       f"{ko_rate:.1f} | {share} | {note} |")

    out.insert(2, "## Flagged moves\n\n" + ("\n".join(f"- {f}" for f in flagged) if flagged else
                                           "None yet.") + "\n")
    return "\n".join(out) + "\n"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run", default="all1")
    parser.add_argument("--last", type=int, default=3000, help="use the most recent N matches")
    parser.add_argument("--out", default=None, help="also write the report here (default runs/<run>/balance.md)")
    args = parser.parse_args()
    rows = load(args.run, args.last)
    if not rows:
        raise SystemExit("no match records yet (runs/<run>/stats_*.jsonl)")
    text = report(rows)
    out = args.out or os.path.join(config.RUNS_DIR, args.run, "balance.md")
    with open(out, "w") as f:
        f.write(text)
    print(text)


if __name__ == "__main__":
    main()

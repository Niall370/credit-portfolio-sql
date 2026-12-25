"""Small independent checks on the analytical outputs. Run with python test_analysis.py."""
from collections import defaultdict
from pathlib import Path
import math
import sqlite3

ROOT = Path(__file__).resolve().parent


def check():
    with sqlite3.connect(ROOT / "credit_portfolio.sqlite") as db:
        db.row_factory = sqlite3.Row

        def query(name):
            return db.execute((ROOT / "sql" / name).read_text()).fetchall()

        assert all(r["failures"] == 0 for r in query("09_data_quality.sql"))
        assert db.execute("PRAGMA integrity_check").fetchone()[0] == "ok"

        # Verify the joins do not multiply statement rows.
        n = db.execute("SELECT COUNT(*) FROM monthly_statements").fetchone()[0]
        assert n == db.execute("SELECT COUNT(*) FROM account_month_features").fetchone()[0]
        portfolio = query("02_portfolio_overview.sql")
        assert len(portfolio) == 12
        assert sum(r["active_accounts"] for r in portfolio) == n
        assert portfolio[-1]["active_accounts"] == 2000

        # Segment totals must reconcile to the latest-month portfolio.
        segments = query("03_utilization_segments.sql")
        assert sum(r["accounts"] for r in segments) == portfolio[-1]["active_accounts"]
        assert sum(r["delinquent_accounts"] for r in segments) == portfolio[-1]["delinquent_accounts"]
        assert math.isclose(sum(r["outstanding_gbp"] for r in segments),
                            portfolio[-1]["outstanding_gbp"], abs_tol=0.01)

        # Transition matrix rows sum to 100%, allowing for rounding.
        transitions = query("04_delinquency_roll_rates.sql")
        assert len(transitions) == 16
        totals = defaultdict(float)
        for row in transitions:
            totals[row["starting_state"]] += row["roll_rate_pct"]
        assert all(math.isclose(x, 100, abs_tol=0.02) for x in totals.values())

        # Independent check: threshold classification must cover every evaluated row.
        backtest = query("07_alert_backtest.sql")
        for r in backtest:
            assert r["tp"] + r["fp"] + r["fn"] + r["tn"] == r["observations"]
            assert math.isclose(r["precision_pct"], 100 * r["tp"] / (r["tp"] + r["fp"]), abs_tol=0.0051)
            assert math.isclose(r["recall_pct"], 100 * r["tp"] / (r["tp"] + r["fn"]), abs_tol=0.0051)
        assert not db.execute("SELECT 1 FROM evaluation_pairs WHERE month = '2025-12-01'").fetchone()

        # Independently recompute holdout threshold-2 results in Python.
        rows = db.execute("""SELECT risk_score, next_delinquent FROM evaluation_pairs
                             WHERE month BETWEEN '2025-10-01' AND '2025-11-01'""").fetchall()
        tp = sum(r[0] >= 2 and r[1] == 1 for r in rows)
        fp = sum(r[0] >= 2 and r[1] == 0 for r in rows)
        holdout = next(r for r in backtest if r["evaluation_period"].startswith("Holdout") and r["threshold"] == 2)
        assert (tp, fp, len(rows)) == (holdout["tp"], holdout["fp"], holdout["observations"])
    db.close()
    print("PASS: integrity, joins, segment reconciliation, roll rates, and backtest arithmetic.")


if __name__ == "__main__":
    check()

"""Generate a reproducible synthetic credit-card portfolio (standard library only)."""
from pathlib import Path
import random
import sqlite3

ROOT = Path(__file__).resolve().parent
DATABASE = ROOT / "credit_portfolio.sqlite"
SEED = 42
N_CUSTOMERS = 1600
N_ACCOUNTS = 2000


def main():
    rng = random.Random(SEED)
    # Build in a temporary file so a failed generation cannot damage the existing database.
    temp = ROOT / "credit_portfolio.building.sqlite"
    if temp.exists():
        temp.unlink()
    with sqlite3.connect(temp) as db:
        db.executescript((ROOT / "sql" / "00_schema.sql").read_text())
        regions = ["London", "South East", "Midlands", "North", "Scotland", "Wales", "Northern Ireland"]
        customers = [(i, rng.choice(regions)) for i in range(1, N_CUSTOMERS + 1)]
        db.executemany("INSERT INTO customers VALUES (?, ?)", customers)

        # Ensure each customer has at least one account; some have a second or more.
        owners = list(range(1, N_CUSTOMERS + 1))
        owners += rng.choices(owners, k=N_ACCOUNTS - N_CUSTOMERS)
        rng.shuffle(owners)
        accounts, statements = [], []

        for account, customer in enumerate(owners, start=1):
            opened = rng.choices(range(1, 10), weights=[24, 12, 12, 10, 10, 9, 8, 8, 7])[0]
            credit_limit = rng.choice([1000, 1500, 2000, 3000, 5000, 7500, 10000]) * 100
            accounts.append((account, customer, f"2025-{opened:02d}-01", credit_limit))

            # Each account has a persistent spending tendency and stress sensitivity.
            vulnerability = rng.betavariate(2, 5)
            typical_util = rng.uniform(0.10, 0.65) + 0.20 * vulnerability
            utilization = typical_util
            shock = False
            dpd = 0

            for month_number in range(opened, 13):
                month = f"2025-{month_number:02d}-01"
                # A temporary financial shock can persist from one month to the next.
                shock = rng.random() < (0.66 if shock else 0.06 + 0.14 * vulnerability)
                # Utilization mean-reverts but can rise during stress.
                utilization = (
                    0.65 * utilization + 0.35 * typical_util
                    + (0.14 if shock else -0.02) + rng.gauss(0, 0.105)
                    + (0.025 if dpd else 0)
                )
                utilization = min(0.99, max(0.01, utilization))
                balance = round(credit_limit * utilization)
                minimum = min(balance, max(2500, round(0.03 * balance)))

                # Illustrative behavioral relationship; NOT calibrated to real-world data.
                miss_probability = (
                    0.025 + 0.16 * vulnerability
                    + 0.24 * shock + 0.22 * (utilization >= 0.75)
                    + 0.25 * (dpd > 0) + 0.09 * (dpd >= 30)
                )
                if rng.random() < min(miss_probability, 0.90):
                    paid = int(minimum * rng.uniform(0.0, 0.95))
                    # A newly observed miss can already be 30 DPD near a reporting cutoff.
                    # This allows events even without a prior warning signal.
                    if dpd:
                        dpd = min(120, dpd + 30)
                    else:
                        dpd = 30 if rng.random() < 0.12 else rng.randint(1, 29)
                else:
                    paid = minimum
                    dpd = 0

                statements.append((account, month, balance, minimum, paid, dpd))

        db.executemany("INSERT INTO accounts VALUES (?, ?, ?, ?)", accounts)
        db.executemany("INSERT INTO monthly_statements VALUES (?, ?, ?, ?, ?, ?)", statements)
        db.executescript((ROOT / "sql" / "01_features.sql").read_text())
        db.commit()

    # sqlite3's context manager commits but does not close the connection.
    db.close()
    temp.replace(DATABASE)
    print(f"Built {DATABASE.name}: {N_CUSTOMERS:,} customers, {N_ACCOUNTS:,} accounts, "
          f"{len(statements):,} monthly statements.")


if __name__ == "__main__":
    main()

"""Run SQL analysis and export each result to a CSV. No external packages required."""
import csv
from pathlib import Path
import sqlite3

ROOT = Path(__file__).resolve().parent
DATABASE = ROOT / "credit_portfolio.sqlite"


def main():
    if not DATABASE.exists():
        raise SystemExit("Database missing. Run: python build_database.py")
    output = ROOT / "results"
    output.mkdir(exist_ok=True)
    with sqlite3.connect(DATABASE) as db:
        # Validate before exporting.
        quality = db.execute((ROOT / "sql/09_data_quality.sql").read_text()).fetchall()
        failures = [(name, count) for name, count in quality if count != 0]
        if failures:
            raise SystemExit(f"Data quality checks failed: {failures}")
        if db.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
            raise SystemExit("SQLite integrity check failed.")

        for path in sorted((ROOT / "sql").glob("*.sql")):
            if path.name[:2] in {"00", "01"}:
                continue
            cursor = db.execute(path.read_text())
            rows = cursor.fetchall()
            dest = output / (path.stem + ".csv")
            with dest.open("w", newline="", encoding="utf-8") as file:
                writer = csv.writer(file)
                writer.writerow([col[0] for col in cursor.description])
                writer.writerows(rows)
            print(f"{dest.name}: {len(rows):,} rows")

        print("\nLatest portfolio snapshot:")
        print(db.execute("SELECT COUNT(*), ROUND(100.0 * AVG(delinquent), 2) "
                         "FROM account_month_features WHERE month = '2025-12-01'").fetchone())
        print("(active accounts, 30+ DPD rate %)")
        print("\nAll data quality checks passed.")
    db.close()


if __name__ == "__main__":
    main()

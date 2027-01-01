"""Build synthetic SQLite fixtures from the GoRich v1.4.0 schema."""
import re
import sqlite3
import subprocess

source = subprocess.check_output(
    ["git", "show", "5a1cde2d8c11b801ff8becf7288d8cb4fb52e9ad:lib/core/db/app_db.dart"],
    text=True)
schema = re.findall(r"CREATE TABLE .*?\n\s*\)", source, re.S)
assert len(schema) == 5
for role in (0, 1):
    db = sqlite3.connect(f"demo{role}.db")
    for table in schema:
        db.execute(table)
    db.execute("PRAGMA user_version=3")
    db.execute("""INSERT INTO family_profile
        (id,room_id,room_key,room_pin,device_id,role,updated_at)
        VALUES(1,'GR-123456','GR-123456:4578','4578',?,?,10)""",
        (f"device{role}", role))
    db.execute("INSERT INTO goals VALUES('g','Demo',10000,NULL,10,NULL)")
    db.execute("""INSERT INTO recurring_rules
        (id,person,tx_type,amount,description,category,day_of_month,updated_at)
        VALUES('r',0,-1,100,'Demo','Tagihan',1,10)""")
    db.execute("""INSERT INTO transactions
        (id,device_id,person,tx_type,amount,description,tx_date,category,created_at,updated_at)
        VALUES(?,?,?,-1,100,'Uji','2026-12-01','Tagihan',10,10)""",
        (f"tx{role}", f"device{role}", role))
    db.execute("INSERT INTO chat_notes VALUES('c',0,'Uji','OK',0,'2026-12-01',10)")
    db.commit()
    db.close()

import re
import pyodbc
import config


def pick_driver():
    if config.DRIVER != "":
        return config.DRIVER
    best = ""
    for name in pyodbc.drivers():
        if name.startswith("ODBC Driver") and "SQL Server" in name and name > best:
            best = name
    if best == "":
        best = "SQL Server"
    return best


def connect():
    cs = "DRIVER={" + pick_driver() + "};SERVER=" + config.SERVER + ";DATABASE=" + config.DATABASE + ";TrustServerCertificate=yes;"
    if config.USERNAME == "":
        cs += "Trusted_Connection=yes;"
    else:
        cs += "UID=" + config.USERNAME + ";PWD=" + config.PASSWORD + ";"
    return pyodbc.connect(cs, autocommit=True)


def to_dicts(cursor):
    cols = []
    for c in cursor.description:
        cols.append(c[0])
    result = []
    for row in cursor.fetchall():
        d = {}
        i = 0
        while i < len(cols):
            d[cols[i]] = row[i]
            i += 1
        result.append(d)
    return result


def query(sql, params=()):
    conn = connect()
    cur = conn.cursor()
    cur.execute(sql, params)
    rows = to_dicts(cur)
    conn.close()
    return rows


def query_one(sql, params=()):
    rows = query(sql, params)
    if len(rows) == 0:
        return None
    return rows[0]


def execute(sql, params=()):
    conn = connect()
    cur = conn.cursor()
    cur.execute(sql, params)
    count = cur.rowcount
    conn.close()
    return count


def call(proc, params):
    marks = ""
    i = 0
    while i < len(params):
        if i > 0:
            marks += ", "
        marks += "?"
        i += 1
    conn = connect()
    cur = conn.cursor()
    cur.execute("EXEC " + proc + " " + marks, params)
    row = cur.fetchone()
    conn.close()
    return row[0]


def error_message(e):
    text = str(e)
    m = re.search(r"\[SQL Server\](.*?)\s*\(\d+\)", text)
    if m:
        msg = m.group(1).strip()
        if "REFERENCE constraint" in msg:
            return "This record is in use elsewhere and cannot be deleted."
        if "UNIQUE KEY" in msg or "duplicate key" in msg:
            return "A record with that value already exists."
        if "CHECK constraint" in msg:
            return "One of the values is not allowed."
        return msg
    return "Database error: " + text

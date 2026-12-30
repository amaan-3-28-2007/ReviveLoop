# ReviveLoop

CS/CE 355 Database Systems project (Section L3).

ReviveLoop is a website for buying and selling reclaimed construction material in Karachi. Suppliers list leftover material, buyers claim it and the payment is held in escrow, and a driver delivers it. The buyer gives the driver a code at delivery, and then the payment is released to the supplier.

Database: Microsoft SQL Server
Front end: Python Flask website (connects to SQL Server with pyodbc)

## Folders

- `SQL/01_DDL.sql` - creates the database, tables, constraints, triggers, views and stored procedures
- `SQL/02_Data.sql` - sample data
- `SQL/03_Demo_Queries.sql` - queries I use in the demo (optional)
- `Source/` - the website code
- `Report.pdf` and `ERD.pdf`

## What you need

- SQL Server (Express is fine) and SSMS
- Python 3.10 or newer
- ODBC Driver 17 or 18 for SQL Server (usually installed with SSMS)

## Setup

**1. Create the database**

Open SSMS and connect to your server. Open `SQL/01_DDL.sql` and press Execute. Then open `SQL/02_Data.sql` and press Execute.

This creates a database called `ReviveLoop` with all the data. If you run both files again it deletes everything and starts fresh.

**2. Set the connection**

Open `Source/config.py` and change `SERVER` to your server name. This is the name you see in SSMS when you connect, for example:

```
SERVER = r"localhost\SQLEXPRESS"
```

Leave `USERNAME` and `PASSWORD` empty if you log in to SSMS with Windows Authentication. If you use a SQL login, put your username and password there.

**3. Install and run**

Open a terminal in the `Source` folder and run:

```
pip install -r requirements.txt
python app.py
```

Then open http://127.0.0.1:5000 in the browser. Keep the terminal open while using the site.

## Test logins

Admin password is `admin123`. Everyone else uses `password123`.

| Role | Email | Password |
|---|---|---|
| Admin | admin@reviveloop.pk | admin123 |
| Supplier | imran@qureshibuilders.pk | password123 |
| Supplier | sana@korangisteel.pk | password123 |
| Supplier | nadia@cliftonsalvage.pk | password123 |
| Supplier | usman@northglass.pk | password123 |
| Buyer | hamza@woodworks.pk | password123 |
| Buyer | ayesha@studiorevive.pk | password123 |
| Buyer | omar@makerspace.pk | password123 |
| Buyer | mehwish@upcycle.pk | password123 |
| Driver | kashif@driver.pk | password123 |
| Driver | bilal@driver.pk | password123 |
| Driver | imtiaz@driver.pk | password123 |
| Driver | waqas@driver.pk | password123 |

These accounts are not approved yet or were rejected, so you can test the verification part:

| Role | Email | Status |
|---|---|---|
| Supplier | farhan@landhimetals.pk | Unverified |
| Buyer | zainab@crafts.pk | Unverified |
| Buyer | rabia@homedecor.pk | Rejected |

## Sample data

- 16 users (1 admin, 5 suppliers, 6 buyers, 4 drivers)
- 16 material lots
- 15 claims, each with an escrow payment and a delivery
  - 6 delivered (payment released)
  - 3 in transit
  - 4 scheduled
  - 2 cancelled (payment refunded)

## Common problems

- **Login timeout or can't connect to the database:** check `SERVER` in `config.py`, and check that the SQL Server service is running (Services > SQL Server).
- **"Data source name not found":** install ODBC Driver 17 or 18 for SQL Server.
- **Page not loading:** make sure `python app.py` is still running in the terminal.

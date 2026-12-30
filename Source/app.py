import os
import uuid
import datetime
from flask import Flask, render_template, request, redirect, url_for, session, flash, abort
from werkzeug.security import generate_password_hash, check_password_hash
import config
import db

app = Flask(__name__)
app.secret_key = config.SECRET_KEY
app.config["MAX_CONTENT_LENGTH"] = 8 * 1024 * 1024

UPLOAD_DIR = os.path.join(app.root_path, "static", "uploads")
ALLOWED = ["png", "jpg", "jpeg", "webp", "pdf"]
PAYMENT_METHODS = ["Bank Transfer", "Card", "JazzCash", "Easypaisa"]
ROLES = ["Supplier", "Buyer", "Driver"]

ICONS = {
    "Reclaimed Wood": "bi-tree",
    "Scrap Metal": "bi-nut",
    "Old Hardware": "bi-wrench-adjustable",
    "Leftover Tiles": "bi-grid-3x3",
    "Glass": "bi-window",
    "Bricks and Stone": "bi-bricks",
}

STATUS_CLASS = {
    "Active": "st-green", "Verified": "st-green", "Completed": "st-green", "Released": "st-green", "Delivered": "st-green",
    "Held": "st-amber", "Unverified": "st-amber", "Scheduled": "st-blue", "In Transit": "st-indigo",
    "Rejected": "st-red", "Cancelled": "st-grey", "Refunded": "st-grey", "Withdrawn": "st-grey", "Sold Out": "st-dark",
}


@app.template_filter("money")
def money(v):
    if v is None:
        return "-"
    return "PKR " + "{:,.0f}".format(float(v))


@app.template_filter("kg")
def kg(v):
    if v is None:
        return "-"
    return "{:,.1f} kg".format(float(v))


@app.template_filter("dt")
def dt(v):
    if v is None or v == "":
        return "-"
    if isinstance(v, str):
        try:
            v = datetime.datetime.fromisoformat(v)
        except ValueError:
            return v
    if isinstance(v, datetime.datetime):
        return v.strftime("%d %b %Y, %I:%M %p")
    return v.strftime("%d %b %Y")


@app.template_filter("status")
def status_class(v):
    return STATUS_CLASS.get(v, "st-grey")


@app.template_filter("icon")
def cat_icon(v):
    return ICONS.get(v, "bi-box-seam")


CATEGORY_IMAGES = {
    "Reclaimed Wood": "img/lots/sheesham-floor-planks.svg",
    "Scrap Metal": "img/lots/mild-steel-offcut-plates.svg",
    "Old Hardware": "img/lots/brass-door-handles.svg",
    "Leftover Tiles": "img/lots/spanish-floor-tiles-boxes.svg",
    "Glass": "img/lots/frosted-window-panes.svg",
    "Bricks and Stone": "img/lots/red-bricks-old-kiln.svg",
    "Sanitary Ware": "img/lots/spanish-floor-tiles-boxes.svg",
}


def slugify(text):
    out = ""
    for ch in text.lower():
        if ch.isalnum():
            out += ch
        elif out != "" and not out.endswith("-"):
            out += "-"
    return out.strip("-")


@app.template_filter("lot_img")
def lot_img(lot):
    if lot.get("photo_path"):
        return lot["photo_path"]
    name = slugify(lot["title"])
    for ext in ["jpg", "jpeg", "png", "webp", "svg"]:
        rel = "img/lots/" + name + "." + ext
        if os.path.exists(os.path.join(app.root_path, "static", rel)):
            return rel
    return CATEGORY_IMAGES.get(lot.get("category_name"), "img/lots/sheesham-floor-planks.svg")


def current_user():
    if "user_id" not in session:
        return None
    return db.query_one("SELECT u.user_id, u.full_name, u.email, u.phone_number, u.role, u.address, u.zone_id, u.account_status, u.review_remarks FROM USER_ACCOUNT u WHERE u.user_id = ?", (session["user_id"],))


@app.context_processor
def inject_user():
    return {"me": current_user()}


def guard(role):
    user = current_user()
    if user is None:
        flash("Please log in first.", "warning")
        return None, redirect(url_for("login"))
    if role != "" and user["role"] != role:
        flash("You do not have access to that page.", "danger")
        return None, redirect(url_for("home"))
    if user["account_status"] != "Verified":
        return None, redirect(url_for("account_status"))
    return user, None


def to_int(v):
    try:
        return int(v)
    except (TypeError, ValueError):
        return None


def to_float(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def text(name):
    v = request.form.get(name, "")
    return v.strip()


def save_upload(f):
    if f is None or f.filename == "":
        return None
    ext = f.filename.rsplit(".", 1)[-1].lower()
    if ext not in ALLOWED:
        return None
    os.makedirs(UPLOAD_DIR, exist_ok=True)
    name = uuid.uuid4().hex + "." + ext
    f.save(os.path.join(UPLOAD_DIR, name))
    return "uploads/" + name


def run(sql, params, ok_msg):
    try:
        db.execute(sql, params)
        flash(ok_msg, "success")
        return True
    except Exception as e:
        flash(db.error_message(e), "danger")
        return False


def lookups():
    return {
        "zones": db.query("SELECT zone_id, zone_name, pickup_radius_km, max_vehicle_load_kg FROM ZONE ORDER BY zone_name"),
        "categories": db.query("SELECT category_id, category_name, carbon_factor_per_kg FROM CATEGORY ORDER BY category_name"),
        "grades": db.query("SELECT grade_id, grade_label, grade_description FROM CONDITION_GRADE ORDER BY grade_label"),
    }


def dashboard_for(role):
    if role == "Admin":
        return url_for("admin_overview")
    if role == "Supplier":
        return url_for("supplier_lots")
    if role == "Driver":
        return url_for("driver_manifest")
    return url_for("browse")


@app.route("/")
def home():
    user = current_user()
    if user is not None and user["account_status"] == "Verified":
        return redirect(dashboard_for(user["role"]))
    lots = db.query("SELECT * FROM vw_LotDetails WHERE lot_status = 'Active' ORDER BY listed_at DESC")
    stats = db.query_one("SELECT COUNT(*) AS completed, SUM(carbon_offset_kg) AS carbon, SUM(COALESCE(verified_weight_kg, estimated_weight_kg)) AS weight FROM vw_ClaimDetails WHERE claim_status = 'Completed'")
    suppliers = db.query_one("SELECT COUNT(*) AS n FROM USER_ACCOUNT WHERE role = 'Supplier' AND account_status = 'Verified'")
    return render_template("home.html", lots=lots[:6], lot_count=len(lots), stats=stats, suppliers=suppliers["n"])


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        email = text("email").lower()
        user = db.query_one("SELECT user_id, password_hash, role, account_status FROM USER_ACCOUNT WHERE email = ?", (email,))
        if user is None or not check_password_hash(user["password_hash"], request.form.get("password", "")):
            flash("Wrong email or password.", "danger")
            return render_template("login.html", email=email)
        session.clear()
        session["user_id"] = user["user_id"]
        if user["account_status"] != "Verified":
            return redirect(url_for("account_status"))
        return redirect(dashboard_for(user["role"]))
    return render_template("login.html", email="")


@app.route("/logout")
def logout():
    session.clear()
    flash("You have been logged out.", "info")
    return redirect(url_for("home"))


@app.route("/register", methods=["GET", "POST"])
def register():
    reqs = db.query("SELECT requirement_id, applies_to_role, document_name, is_mandatory FROM VERIFICATION_REQUIREMENT ORDER BY applies_to_role, is_mandatory DESC, document_name")
    data = lookups()
    form = request.form
    if request.method == "POST":
        role = text("role")
        errors = []
        if role not in ROLES:
            errors.append("Pick a role.")
        for f in ["full_name", "email", "phone_number", "address"]:
            if text(f) == "":
                errors.append("Fill in every required field.")
                break
        if len(request.form.get("password", "")) < 6:
            errors.append("Password must be at least 6 characters.")
        if request.form.get("password", "") != request.form.get("confirm", ""):
            errors.append("Passwords do not match.")
        zone_id = to_int(form.get("zone_id"))
        if zone_id is None:
            errors.append("Choose your zone.")
        capacity = None
        if role == "Driver":
            capacity = to_float(form.get("vehicle_capacity_kg"))
            if capacity is None or capacity <= 0:
                errors.append("Enter a valid vehicle capacity.")
        for r in reqs:
            if r["applies_to_role"] == role and r["is_mandatory"] and text("doc_" + str(r["requirement_id"])) == "":
                errors.append(r["document_name"] + " is required.")
        if len(errors) > 0:
            for e in errors:
                flash(e, "danger")
            return render_template("register.html", reqs=reqs, form=form, **data)
        business_name = None
        business_type = None
        vehicle_type = None
        vehicle_reg = None
        if role == "Supplier":
            business_name = text("business_name") or None
            business_type = text("business_type") or None
        if role == "Driver":
            vehicle_type = text("vehicle_type") or None
            vehicle_reg = text("vehicle_reg_no").upper() or None
        try:
            user_id = db.call("sp_RegisterUser", (text("full_name"), text("email").lower(), text("phone_number"), generate_password_hash(request.form.get("password")), role, text("address"), zone_id, business_name, business_type, vehicle_type, vehicle_reg, capacity))
        except Exception as e:
            flash(db.error_message(e), "danger")
            return render_template("register.html", reqs=reqs, form=form, **data)
        for r in reqs:
            rid = str(r["requirement_id"])
            number = text("doc_" + rid)
            if r["applies_to_role"] == role and number != "":
                path = save_upload(request.files.get("file_" + rid))
                db.execute("INSERT INTO USER_DOCUMENT (user_id, requirement_id, document_number, file_path) VALUES (?, ?, ?, ?)", (user_id, r["requirement_id"], number, path))
        session.clear()
        session["user_id"] = user_id
        flash("Account created. An admin will review your documents.", "success")
        return redirect(url_for("account_status"))
    return render_template("register.html", reqs=reqs, form=form, **data)


@app.route("/account")
def account_status():
    user = current_user()
    if user is None:
        return redirect(url_for("login"))
    docs = db.query("SELECT r.document_name, r.is_mandatory, d.document_number, d.submitted_at FROM VERIFICATION_REQUIREMENT r LEFT JOIN USER_DOCUMENT d ON d.requirement_id = r.requirement_id AND d.user_id = ? WHERE r.applies_to_role = ? ORDER BY r.is_mandatory DESC, r.document_name", (user["user_id"], user["role"]))
    return render_template("account.html", user=user, docs=docs)


@app.route("/browse")
def browse():
    user, stop = guard("Buyer")
    if stop:
        return stop
    a = request.args
    sql = "SELECT * FROM vw_LotDetails WHERE lot_status = 'Active'"
    params = []
    if to_int(a.get("category")) is not None:
        sql += " AND category_id = ?"
        params.append(to_int(a.get("category")))
    if to_int(a.get("grade")) is not None:
        sql += " AND grade_id = ?"
        params.append(to_int(a.get("grade")))
    if to_int(a.get("zone")) is not None:
        sql += " AND zone_id = ?"
        params.append(to_int(a.get("zone")))
    if to_float(a.get("min_price")) is not None:
        sql += " AND unit_price >= ?"
        params.append(to_float(a.get("min_price")))
    if to_float(a.get("max_price")) is not None:
        sql += " AND unit_price <= ?"
        params.append(to_float(a.get("max_price")))
    q = a.get("q", "").strip()
    if q != "":
        sql += " AND (title LIKE ? OR description LIKE ?)"
        params.append("%" + q + "%")
        params.append("%" + q + "%")
    sort = a.get("sort", "new")
    if sort == "low":
        sql += " ORDER BY unit_price ASC"
    elif sort == "high":
        sql += " ORDER BY unit_price DESC"
    else:
        sql += " ORDER BY listed_at DESC"
    lots = db.query(sql, tuple(params))
    return render_template("buyer/browse.html", lots=lots, args=a, **lookups())


@app.route("/claim/<int:lot_id>", methods=["GET", "POST"])
def claim(lot_id):
    user, stop = guard("Buyer")
    if stop:
        return stop
    lot = db.query_one("SELECT * FROM vw_LotDetails WHERE lot_id = ?", (lot_id,))
    if lot is None:
        abort(404)
    if request.method == "POST":
        qty = to_int(request.form.get("quantity"))
        method = text("payment_method")
        address = text("dropoff_address")
        if qty is None or method not in PAYMENT_METHODS or address == "":
            flash("Enter a quantity, payment method and drop-off address.", "danger")
        else:
            try:
                claim_id = db.call("sp_ClaimLot", (user["user_id"], lot_id, qty, method, address))
                flash("Claim placed. Your payment is held in escrow until delivery is confirmed.", "success")
                return redirect(url_for("document", claim_id=claim_id))
            except Exception as e:
                flash(db.error_message(e), "danger")
        lot = db.query_one("SELECT * FROM vw_LotDetails WHERE lot_id = ?", (lot_id,))
    return render_template("buyer/claim.html", lot=lot, methods=PAYMENT_METHODS, form=request.form)


@app.route("/my-claims")
def my_claims():
    user, stop = guard("Buyer")
    if stop:
        return stop
    claims = db.query("SELECT * FROM vw_ClaimDetails WHERE buyer_id = ? ORDER BY claimed_at DESC", (user["user_id"],))
    return render_template("buyer/claims.html", claims=claims)


@app.route("/my-claims/<int:claim_id>/cancel", methods=["POST"])
def cancel_claim(claim_id):
    user, stop = guard("Buyer")
    if stop:
        return stop
    try:
        db.call("sp_CancelClaim", (user["user_id"], claim_id))
        flash("Claim cancelled and payment refunded.", "success")
    except Exception as e:
        flash(db.error_message(e), "danger")
    return redirect(url_for("my_claims"))


@app.route("/document/<int:claim_id>")
def document(claim_id):
    user, stop = guard("")
    if stop:
        return stop
    c = db.query_one("SELECT * FROM vw_ClaimDetails WHERE claim_id = ?", (claim_id,))
    if c is None:
        abort(404)
    uid = user["user_id"]
    if user["role"] != "Admin" and uid != c["buyer_id"] and uid != c["supplier_id"] and uid != c["driver_id"]:
        abort(403)
    return render_template("document.html", c=c)


@app.route("/supplier/lots")
def supplier_lots():
    user, stop = guard("Supplier")
    if stop:
        return stop
    lots = db.query("SELECT * FROM vw_LotDetails WHERE supplier_id = ? ORDER BY listed_at DESC", (user["user_id"],))
    return render_template("supplier/lots.html", lots=lots)


@app.route("/supplier/lots/new", methods=["GET", "POST"])
def new_lot():
    user, stop = guard("Supplier")
    if stop:
        return stop
    data = lookups()
    if request.method == "POST":
        f = request.form
        category_id = to_int(f.get("category_id"))
        grade_id = to_int(f.get("grade_id"))
        zone_id = to_int(f.get("zone_id"))
        weight = to_float(f.get("unit_weight_kg"))
        qty = to_int(f.get("total_quantity"))
        price = to_float(f.get("unit_price"))
        min_qty = to_int(f.get("min_order_qty"))
        ok = True
        if category_id is None or grade_id is None or zone_id is None or text("title") == "" or text("pickup_address") == "":
            ok = False
        if weight is None or weight <= 0 or qty is None or qty <= 0 or price is None or price < 0 or min_qty is None or min_qty < 1:
            ok = False
        if ok and min_qty > qty:
            flash("Minimum order cannot be more than the total quantity.", "danger")
            return render_template("supplier/new_lot.html", form=f, **data)
        if not ok:
            flash("Fill in every required field with valid numbers.", "danger")
            return render_template("supplier/new_lot.html", form=f, **data)
        photo = save_upload(request.files.get("photo"))
        reserved = 0
        if f.get("reserved_price_only"):
            reserved = 1
        if run("INSERT INTO MATERIAL_LOT (supplier_id, category_id, grade_id, zone_id, title, description, pickup_address, unit_weight_kg, dimensions, photo_path, total_quantity, unit_price, min_order_qty, reserved_price_only) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
               (user["user_id"], category_id, grade_id, zone_id, text("title"), text("description") or None, text("pickup_address"), weight, text("dimensions") or None, photo, qty, price, min_qty, reserved),
               "Lot listed on the marketplace."):
            return redirect(url_for("supplier_lots"))
        return render_template("supplier/new_lot.html", form=f, **data)
    return render_template("supplier/new_lot.html", form={"pickup_address": user["address"] or "", "zone_id": str(user["zone_id"]), "min_order_qty": "1"}, **data)


@app.route("/supplier/lots/<int:lot_id>/update", methods=["POST"])
def update_lot(lot_id):
    user, stop = guard("Supplier")
    if stop:
        return stop
    action = request.form.get("action")
    if action == "withdraw":
        run("UPDATE MATERIAL_LOT SET is_withdrawn = 1 WHERE lot_id = ? AND supplier_id = ?", (lot_id, user["user_id"]), "Lot withdrawn from the marketplace.")
    elif action == "relist":
        run("UPDATE MATERIAL_LOT SET is_withdrawn = 0 WHERE lot_id = ? AND supplier_id = ?", (lot_id, user["user_id"]), "Lot is back on the marketplace.")
    else:
        price = to_float(request.form.get("unit_price"))
        min_qty = to_int(request.form.get("min_order_qty"))
        reserved = 0
        if request.form.get("reserved_price_only"):
            reserved = 1
        if price is None or price < 0 or min_qty is None or min_qty < 1:
            flash("Enter a valid price and minimum order.", "danger")
        else:
            run("UPDATE MATERIAL_LOT SET unit_price = ?, min_order_qty = ?, reserved_price_only = ? WHERE lot_id = ? AND supplier_id = ?", (price, min_qty, reserved, lot_id, user["user_id"]), "Lot updated.")
    return redirect(url_for("supplier_lots"))


@app.route("/supplier/orders")
def supplier_orders():
    user, stop = guard("Supplier")
    if stop:
        return stop
    claims = db.query("SELECT * FROM vw_ClaimDetails WHERE supplier_id = ? ORDER BY claimed_at DESC", (user["user_id"],))
    held = 0
    released = 0
    for c in claims:
        if c["escrow_status"] == "Held":
            held += float(c["amount_held"])
        if c["escrow_status"] == "Released":
            released += float(c["amount_held"])
    return render_template("supplier/orders.html", claims=claims, held=held, released=released)


@app.route("/driver")
def driver_manifest():
    user, stop = guard("Driver")
    if stop:
        return stop
    active = db.query("SELECT * FROM vw_ClaimDetails WHERE driver_id = ? AND delivery_status IN ('Scheduled', 'In Transit') ORDER BY scheduled_date, claimed_at", (user["user_id"],))
    done = db.query("SELECT * FROM vw_ClaimDetails WHERE driver_id = ? AND delivery_status IN ('Delivered', 'Cancelled') ORDER BY claimed_at DESC", (user["user_id"],))
    vehicle = db.query_one("SELECT vehicle_type, vehicle_reg_no, vehicle_capacity_kg FROM DRIVER WHERE user_id = ?", (user["user_id"],))
    return render_template("driver/manifest.html", active=active, done=done, vehicle=vehicle, today=datetime.date.today())


@app.route("/driver/<int:claim_id>/<action>", methods=["POST"])
def driver_action(claim_id, action):
    user, stop = guard("Driver")
    if stop:
        return stop
    try:
        if action == "pickup":
            db.call("sp_RecordPickup", (user["user_id"], claim_id, to_float(request.form.get("verified_weight_kg"))))
            flash("Pickup recorded. Delivery is now In Transit.", "success")
        elif action == "confirm":
            db.call("sp_ConfirmDelivery", (user["user_id"], claim_id, text("code")))
            flash("Delivery confirmed. Escrow released to the supplier.", "success")
        else:
            abort(404)
    except Exception as e:
        flash(db.error_message(e), "danger")
    return redirect(url_for("driver_manifest"))


@app.route("/admin")
def admin_overview():
    user, stop = guard("Admin")
    if stop:
        return stop
    escrow = db.query("SELECT escrow_status, COUNT(*) AS n, SUM(amount_held) AS total FROM vw_ClaimDetails GROUP BY escrow_status")
    totals = {"Held": [0, 0], "Released": [0, 0], "Refunded": [0, 0]}
    for e in escrow:
        totals[e["escrow_status"]] = [e["n"], float(e["total"] or 0)]
    pending = db.query_one("SELECT COUNT(*) AS n FROM USER_ACCOUNT WHERE account_status = 'Unverified'")
    lots = db.query_one("SELECT COUNT(*) AS n FROM vw_LotDetails WHERE lot_status = 'Active'")
    carbon = db.query_one("SELECT SUM(carbon_offset_kg) AS c FROM vw_ClaimDetails WHERE claim_status = 'Completed'")
    claims = db.query("SELECT * FROM vw_ClaimDetails ORDER BY claimed_at DESC")
    return render_template("admin/overview.html", totals=totals, pending=pending["n"], lots=lots["n"], carbon=carbon["c"], claims=claims[:12])


@app.route("/admin/verify")
def admin_verify():
    user, stop = guard("Admin")
    if stop:
        return stop
    role = request.args.get("role", "")
    status = request.args.get("status", "Unverified")
    sql = "SELECT u.user_id, u.full_name, u.email, u.role, u.account_status, u.created_at, z.zone_name FROM USER_ACCOUNT u LEFT JOIN ZONE z ON z.zone_id = u.zone_id WHERE u.role <> 'Admin'"
    params = []
    if role in ROLES:
        sql += " AND u.role = ?"
        params.append(role)
    if status in ["Unverified", "Verified", "Rejected"]:
        sql += " AND u.account_status = ?"
        params.append(status)
    sql += " ORDER BY u.created_at DESC"
    accounts = db.query(sql, tuple(params))
    return render_template("admin/verify.html", accounts=accounts, role=role, status=status, roles=ROLES)


@app.route("/admin/verify/<int:user_id>", methods=["GET", "POST"])
def admin_verify_user(user_id):
    admin, stop = guard("Admin")
    if stop:
        return stop
    if request.method == "POST":
        try:
            db.call("sp_VerifyAccount", (admin["user_id"], user_id, text("decision"), text("remarks") or None))
            flash("Account marked " + text("decision") + ".", "success")
            return redirect(url_for("admin_verify"))
        except Exception as e:
            flash(db.error_message(e), "danger")
    u = db.query_one("SELECT u.*, z.zone_name, a.full_name AS verified_by_name FROM USER_ACCOUNT u LEFT JOIN ZONE z ON z.zone_id = u.zone_id LEFT JOIN USER_ACCOUNT a ON a.user_id = u.verified_by WHERE u.user_id = ? AND u.role <> 'Admin'", (user_id,))
    if u is None:
        abort(404)
    extra = None
    if u["role"] == "Supplier":
        extra = db.query_one("SELECT business_name, business_type FROM SUPPLIER WHERE user_id = ?", (user_id,))
    if u["role"] == "Driver":
        extra = db.query_one("SELECT vehicle_type, vehicle_reg_no, vehicle_capacity_kg FROM DRIVER WHERE user_id = ?", (user_id,))
    docs = db.query("SELECT r.document_name, r.is_mandatory, d.document_number, d.file_path, d.submitted_at FROM VERIFICATION_REQUIREMENT r LEFT JOIN USER_DOCUMENT d ON d.requirement_id = r.requirement_id AND d.user_id = ? WHERE r.applies_to_role = ? ORDER BY r.is_mandatory DESC, r.document_name", (user_id, u["role"]))
    return render_template("admin/verify_user.html", u=u, extra=extra, docs=docs)


@app.route("/admin/categories", methods=["GET", "POST"])
def admin_categories():
    user, stop = guard("Admin")
    if stop:
        return stop
    if request.method == "POST":
        a = request.form.get("action")
        factor = to_float(request.form.get("carbon_factor_per_kg"))
        if a == "add_category" or a == "update_category":
            if text("category_name") == "" or factor is None or factor < 0:
                flash("Enter a category name and a valid carbon factor.", "danger")
            elif a == "add_category":
                run("INSERT INTO CATEGORY (category_name, carbon_factor_per_kg) VALUES (?, ?)", (text("category_name"), factor), "Category added.")
            else:
                run("UPDATE CATEGORY SET category_name = ?, carbon_factor_per_kg = ? WHERE category_id = ?", (text("category_name"), factor, to_int(request.form.get("id"))), "Category updated.")
        elif a == "delete_category":
            run("DELETE FROM CATEGORY WHERE category_id = ?", (to_int(request.form.get("id")),), "Category deleted.")
        elif a == "add_grade" or a == "update_grade":
            if text("grade_label") == "":
                flash("Enter a grade label.", "danger")
            elif a == "add_grade":
                run("INSERT INTO CONDITION_GRADE (grade_label, grade_description) VALUES (?, ?)", (text("grade_label"), text("grade_description") or None), "Grade added.")
            else:
                run("UPDATE CONDITION_GRADE SET grade_label = ?, grade_description = ? WHERE grade_id = ?", (text("grade_label"), text("grade_description") or None, to_int(request.form.get("id"))), "Grade updated.")
        elif a == "delete_grade":
            run("DELETE FROM CONDITION_GRADE WHERE grade_id = ?", (to_int(request.form.get("id")),), "Grade deleted.")
        return redirect(url_for("admin_categories"))
    return render_template("admin/categories.html", **lookups())


@app.route("/admin/zones", methods=["GET", "POST"])
def admin_zones():
    user, stop = guard("Admin")
    if stop:
        return stop
    if request.method == "POST":
        a = request.form.get("action")
        radius = to_float(request.form.get("pickup_radius_km"))
        load = to_float(request.form.get("max_vehicle_load_kg"))
        if a == "delete":
            run("DELETE FROM ZONE WHERE zone_id = ?", (to_int(request.form.get("id")),), "Zone deleted.")
        elif text("zone_name") == "" or radius is None or radius <= 0 or load is None or load <= 0:
            flash("Enter a zone name, a pickup radius and a maximum load above zero.", "danger")
        elif a == "add":
            run("INSERT INTO ZONE (zone_name, pickup_radius_km, max_vehicle_load_kg) VALUES (?, ?, ?)", (text("zone_name"), radius, load), "Zone added.")
        else:
            run("UPDATE ZONE SET zone_name = ?, pickup_radius_km = ?, max_vehicle_load_kg = ? WHERE zone_id = ?", (text("zone_name"), radius, load, to_int(request.form.get("id"))), "Zone updated.")
        return redirect(url_for("admin_zones"))
    zones = db.query("SELECT z.zone_id, z.zone_name, z.pickup_radius_km, z.max_vehicle_load_kg, (SELECT COUNT(*) FROM MATERIAL_LOT l WHERE l.zone_id = z.zone_id) AS lots, (SELECT COUNT(*) FROM USER_ACCOUNT u WHERE u.zone_id = z.zone_id) AS users FROM ZONE z ORDER BY z.zone_name")
    return render_template("admin/zones.html", zones=zones)


@app.route("/admin/requirements", methods=["GET", "POST"])
def admin_requirements():
    user, stop = guard("Admin")
    if stop:
        return stop
    if request.method == "POST":
        a = request.form.get("action")
        mandatory = 0
        if request.form.get("is_mandatory"):
            mandatory = 1
        if a == "delete":
            run("DELETE FROM VERIFICATION_REQUIREMENT WHERE requirement_id = ?", (to_int(request.form.get("id")),), "Requirement deleted.")
        elif text("applies_to_role") not in ROLES or text("document_name") == "":
            flash("Choose a role and name the document.", "danger")
        elif a == "add":
            run("INSERT INTO VERIFICATION_REQUIREMENT (applies_to_role, document_name, is_mandatory) VALUES (?, ?, ?)", (text("applies_to_role"), text("document_name"), mandatory), "Requirement added.")
        else:
            run("UPDATE VERIFICATION_REQUIREMENT SET applies_to_role = ?, document_name = ?, is_mandatory = ? WHERE requirement_id = ?", (text("applies_to_role"), text("document_name"), mandatory, to_int(request.form.get("id"))), "Requirement updated.")
        return redirect(url_for("admin_requirements"))
    reqs = db.query("SELECT r.requirement_id, r.applies_to_role, r.document_name, r.is_mandatory, (SELECT COUNT(*) FROM USER_DOCUMENT d WHERE d.requirement_id = r.requirement_id) AS submitted FROM VERIFICATION_REQUIREMENT r ORDER BY r.applies_to_role, r.document_name")
    return render_template("admin/requirements.html", reqs=reqs, roles=ROLES)


@app.errorhandler(403)
def forbidden(e):
    return render_template("error.html", code=403, message="You are not allowed to see this page."), 403


@app.errorhandler(404)
def not_found(e):
    return render_template("error.html", code=404, message="That page does not exist."), 404


if __name__ == "__main__":
    app.run(debug=os.environ.get("RL_DEBUG") == "1")

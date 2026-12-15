"""Deterministic bulk seeder for company-free Enterprise Demo data (5,600+ records)."""

import json
import random
from datetime import datetime, timedelta, timezone

from .db import get_conn

FIRST_NAMES = [
    "Elena", "Marcus", "Priya", "David", "Sofia", "Liam", "Hannah", "Kenji",
    "Amara", "Noah", "Claire", "Mateo", "Nadia", "Oliver", "Mei", "Daniel",
    "Zara", "Lucas", "Aisha", "Ethan", "Yuki", "Chloe", "Rohan", "Grace",
    "Samuel", "Maya", "Victor", "Isabella", "Tariq", "Audrey", "Leo", "Freya",
]
LAST_NAMES = [
    "Vance", "Chen", "Nair", "Kim", "Morales", "Patel", "Schmidt", "Tanaka",
    "Okafor", "Bennett", "Laurent", "Silva", "Alvarez", "Park", "Rossi", "Brooks",
    "Kowalski", "Singh", "Jensen", "Foster", "Nakamura", "Hayes", "Carter", "Ng",
]
BUSINESS_NOUNS = [
    "Artisan Foods", "Supply Co.", "Logistics Hub", "Fresh Market", "Cold Chain",
    "Distribution", "Retail Partners", "Roasters", "Specialty Goods", "Wholesale",
    "Health Mart", "Express Depot",
]
CITIES = [
    "Singapore", "London", "Austin", "Tokyo", "Berlin", "Sydney", "Toronto", "Zurich",
]
SEGMENTS = [
    "SME Merchant",
    "Commercial Distributor",
    "Retail Mass Affluent",
    "Mid-Market Partner",
    "Corporate Supplier",
]
LOCATIONS = [
    ("Central Hub #14", "Singapore"),
    ("Metro Store #08", "Austin"),
    ("North Depot #02", "London"),
    ("Harbor Logistics DC", "Singapore"),
    ("Westside Market #11", "Austin"),
    ("Thames Fulfillment #04", "London"),
    ("Shibuya Express #06", "Tokyo"),
    ("Kanto Mill DC", "Tokyo"),
    ("Mitte Store #03", "Berlin"),
    ("Brandenburg Hub", "Berlin"),
    ("Sydney Quay #05", "Sydney"),
    ("Botany Bay DC", "Sydney"),
    ("Downtown Store #09", "Toronto"),
    ("Ontario Regional Hub", "Toronto"),
    ("Lakefront Retail #01", "Zurich"),
    ("Alpine Supply DC", "Zurich"),
]

ERP_CATALOG_SEED = [
    ("SKU-FLR-25", "Organic Bakery Flour 25kg", "Harvest", "Baking Ingredients", "Bag", 48.00, "Horizon Grain Supply"),
    ("SKU-FLR-50", "Commercial Bread Flour 50kg", "Harvest", "Baking Ingredients", "Bag", 92.00, "Horizon Grain Supply"),
    ("SKU-CAK-10", "Fine Pastry Flour 10kg", "Harvest", "Baking Ingredients", "Bag", 24.50, "Horizon Grain Supply"),
    ("SKU-COF-30", "Artisan Espresso Roast Box (30)", "RoastCo", "Beverages", "Box", 34.00, "Pacific Beverage Group"),
    ("SKU-TEA-24", "Cold Brew Green Tea Case (24)", "RoastCo", "Beverages", "Case", 28.00, "Pacific Beverage Group"),
    ("SKU-OIL-05", "Refined Sunflower Oil 5L", "PantryPro", "Pantry Staples", "Jerrycan", 38.50, "Global Edible Oils"),
    ("SKU-NDL-24", "Savory Ramen Multi-Pack (24)", "QuickBite", "Packaged Foods", "Case", 21.00, "Metro Foods Co."),
    ("SKU-SNK-20", "Sea Salt Butter Crackers (20)", "QuickBite", "Snacks", "Carton", 32.00, "Metro Foods Co."),
    ("SKU-RTE-12", "Ready-to-Eat Bento Assortment", "FreshLine", "Ready-to-Eat", "Tray", 46.00, "Central Commissary"),
    ("SKU-DRK-24", "Iced Oat Latte Ready Cup (24)", "FreshLine", "Coffee", "Case", 42.00, "Central Commissary"),
    ("SKU-VIT-10", "Daily Vitamin C 1000mg Pack", "CarePlus", "Wellness", "Box", 19.00, "MedSupply Direct"),
    ("SKU-KIT-50", "Workplace First-Aid Refill Kit", "CarePlus", "Personal Care", "Box", 27.50, "MedSupply Direct"),
]

COUNTERPARTIES = [
    "Horizon Grain Supply",
    "Central Hub #14 POS",
    "Metro Store #08 POS",
    "North Depot #02 Clearing",
    "Pacific Beverage Group",
    "Global Edible Oils",
    "Central Commissary",
    "MedSupply Direct",
    "Merchant Clearing Gateway",
    "Policy Premium Desk",
]

TX_TYPES = ["B2B_TRANSFER", "QR_PAYMENT", "MERCHANT_SETTLEMENT", "BILL_PAY", "PAYROLL_DISBURSEMENT"]
LOYALTY_TIERS = ["PLATINUM", "GOLD", "SILVER", "ENTERPRISE_PARTNER"]
CATEGORY_POOLS = [
    ["Baking Ingredients", "Dairy", "Beverages"],
    ["B2B Wholesale", "Grain & Flour", "Beverages"],
    ["Ready-to-Eat", "Coffee", "Personal Care"],
    ["Packaged Foods", "Snacks", "Pantry Staples"],
    ["Wellness", "Personal Care", "Beverages"],
]
LOAN_PURPOSES = [
    "Working capital for seasonal raw material stock and regional hub expansion",
    "Cold-chain fleet lease and automated refrigeration upgrade",
    "Multi-store POS modernization and inventory safety buffer",
    "B2B wholesale procurement line for high-velocity beverage SKUs",
    "Commercial bakery production equipment and fulfillment scaling",
]
INSURANCE_PLANS = [
    ("Education Saver Plan", 30_000.00, 950.00),
    ("Key-Person Protection", 150_000.00, 3_800.00),
    ("Starter Life + Hospital Cash", 10_000.00, 280.00),
    ("Family Shield Term Cover", 50_000.00, 1_200.00),
    ("Business Owner Continuity Plan", 75_000.00, 1_750.00),
]


def seed_if_empty() -> dict[str, int]:
    """Seed 5,600+ neutral enterprise records if customers table is empty."""
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT COUNT(*) AS cnt FROM customers")
            row = cur.fetchone()
            if row and row["cnt"] > 0:
                return {"seeded": 0, "existing_customers": row["cnt"]}

        rng = random.Random(20261215)
        base_dt = datetime(2026, 12, 15, 9, 0, 0, tzinfo=timezone.utc)

        customers_rows = []
        wallets_rows = []

        # Flagship Showcase Personas
        customers_rows.append((
            "CUST-1001",
            "Elena Vance (Apex Artisan Foods SME)",
            "Apex Artisan Foods SME",
            "SME Merchant",
            "Singapore",
            "+65-8120-4401",
            "TAX-882-0101",
            "ACC-SME-40192",
            42_500.00,
            36,
            18_400.00,
            2_100.00,
            11.40,
            760,
            True,
            "PLATINUM",
            14,
            620.00,
            44.29,
            "Central Hub #14",
            json.dumps(["Baking Ingredients", "Dairy", "Beverages"]),
            "Organic Bakery Flour 25kg low stock (4 bags left at Central Hub #14)",
        ))
        wallets_rows.append(("WLT-990144", "CUST-1001", 15_850.00, "Tier 3 (Merchant)", 92_000.00, "ACTIVE"))

        customers_rows.append((
            "CUST-1002",
            "Marcus Chen (Meridian Regional Distribution)",
            "Meridian Regional Distribution",
            "Commercial Distributor",
            "London",
            "+44-7700-900412",
            "TAX-882-0102",
            "ACC-CORP-77821",
            118_000.00,
            48,
            65_000.00,
            14_500.00,
            22.30,
            795,
            True,
            "ENTERPRISE_PARTNER",
            30,
            24_000.00,
            800.00,
            "North Depot #02",
            json.dumps(["B2B Wholesale", "Grain & Flour", "Beverages"]),
            "Regional fulfillment active; seasonal inventory financing under review",
        ))
        wallets_rows.append(("WLT-882019", "CUST-1002", 42_400.00, "Tier 3 (Distributor)", 415_000.00, "ACTIVE"))

        customers_rows.append((
            "CUST-1003",
            "Priya Nair",
            "Priya Nair (Retail)",
            "Retail Mass Affluent",
            "Austin",
            "+1-512-555-0193",
            "TAX-882-0103",
            "ACC-SAV-19044",
            8_900.00,
            24,
            5_400.00,
            0.00,
            0.00,
            720,
            True,
            "GOLD",
            22,
            840.00,
            38.18,
            "Metro Store #08",
            json.dumps(["Ready-to-Eat", "Coffee", "Personal Care"]),
            "High-frequency retail shopper; eligible for Starter Protection + cashback bundle",
        ))
        wallets_rows.append(("WLT-554012", "CUST-1003", 1_410.00, "Tier 2 (Verified)", 0.00, "ACTIVE"))

        # Extended Anchor Personas (Edge cases: High DSR, Opt-Out Consent, Clearing Timeout, Lapsed Policy, Open Claim)
        customers_rows.append((
            "CUST-1004",
            "Kenji Tanaka (Kanto Food Logistics)",
            "Kanto Food Logistics",
            "Commercial Distributor",
            "Tokyo",
            "+81-90-4410-8821",
            "TAX-882-0104",
            "ACC-CORP-55210",
            28_400.00,
            18,
            14_200.00,
            3_900.00,
            27.46,
            665,
            True,
            "GOLD",
            19,
            3_800.00,
            200.00,
            "Kanto Mill DC",
            json.dumps(["Packaged Foods", "Snacks", "Pantry Staples"]),
            "Savory Ramen Multi-Pack critical stockout at Kanto Mill DC (2 cases left)",
        ))
        wallets_rows.append(("WLT-661204", "CUST-1004", 9_320.00, "Tier 3 (Distributor)", 118_000.00, "ACTIVE"))

        customers_rows.append((
            "CUST-1005",
            "Sofia Morales (Mitte Fresh Market)",
            "Mitte Fresh Market",
            "SME Merchant",
            "Berlin",
            "+49-151-2204-7790",
            "TAX-882-0105",
            "ACC-SME-61904",
            31_900.00,
            29,
            21_500.00,
            2_600.00,
            12.09,
            748,
            False,
            "PLATINUM",
            25,
            4_150.00,
            166.00,
            "Brandenburg Hub",
            json.dumps(["Pantry Staples", "Baking Ingredients", "Beverages"]),
            "Customer opted out of cross-domain data sharing (groupDataConsent = false)",
        ))
        wallets_rows.append(("WLT-661205", "CUST-1005", 11_750.00, "Tier 3 (Merchant)", 142_000.00, "ACTIVE"))

        customers_rows.append((
            "CUST-1006",
            "David Okafor (Harbor Cold Chain)",
            "Harbor Cold Chain",
            "Mid-Market Partner",
            "Sydney",
            "+61-412-883-920",
            "TAX-882-0106",
            "ACC-CORP-84102",
            94_600.00,
            52,
            48_000.00,
            8_100.00,
            16.88,
            810,
            True,
            "ENTERPRISE_PARTNER",
            28,
            9_600.00,
            342.86,
            "Botany Bay DC",
            json.dumps(["B2B Wholesale", "Grain & Flour", "Beverages"]),
            "Lapsed Business Continuity insurance policy ready for renewal offer",
        ))
        wallets_rows.append(("WLT-661206", "CUST-1006", 29_400.00, "Tier 3 (Distributor)", 290_000.00, "ACTIVE"))

        customers_rows.append((
            "CUST-1007",
            "Amara Patel (Ontario Wellness Retail)",
            "Ontario Wellness Retail",
            "SME Merchant",
            "Toronto",
            "+1-416-555-0148",
            "TAX-882-0107",
            "ACC-SME-73411",
            36_200.00,
            34,
            19_800.00,
            1_800.00,
            9.09,
            772,
            True,
            "PLATINUM",
            16,
            2_950.00,
            184.38,
            "Ontario Regional Hub",
            json.dumps(["Wellness", "Personal Care", "Beverages"]),
            "Cold Brew Green Tea low stock at Ontario Regional Hub; duplicate B2B debit flagged",
        ))
        wallets_rows.append(("WLT-661207", "CUST-1007", 14_600.00, "Tier 3 (Merchant)", 105_000.00, "ACTIVE"))

        customers_rows.append((
            "CUST-1008",
            "Oliver Laurent (Alpine Specialty Supply)",
            "Alpine Specialty Supply",
            "Corporate Supplier",
            "Zurich",
            "+41-79-555-0182",
            "TAX-882-0108",
            "ACC-CORP-90214",
            162_000.00,
            60,
            82_000.00,
            11_200.00,
            13.66,
            828,
            True,
            "ENTERPRISE_PARTNER",
            32,
            18_400.00,
            575.00,
            "Alpine Supply DC",
            json.dumps(["Wellness", "Personal Care", "Beverages"]),
            "Daily Vitamin C 1000mg Pack critical stockout at Alpine Supply DC (1 box left)",
        ))
        wallets_rows.append(("WLT-661208", "CUST-1008", 54_800.00, "Tier 3 (Distributor)", 520_000.00, "ACTIVE"))

        for idx in range(1009, 1801):
            cid = f"CUST-{idx}"
            fn = rng.choice(FIRST_NAMES)
            ln = rng.choice(LAST_NAMES)
            person = f"{fn} {ln}"
            seg = rng.choice(SEGMENTS)
            city = rng.choice(CITIES)
            loc_choices = [loc[0] for loc in LOCATIONS if loc[1] == city] or [loc[0] for loc in LOCATIONS]
            primary_store = rng.choice(loc_choices)
            if seg != "Retail Mass Affluent":
                biz = f"{ln} {rng.choice(BUSINESS_NOUNS)}"
                display_name = f"{person} ({biz})"
                bal = float(rng.randint(8, 190) * 1_000)
                inflow = float(rng.randint(7, 85) * 1_000)
                emi = float(rng.choice([0, 1_200, 2_500, 4_800, 8_500, 12_000]))
                wallet_bal = float(rng.randint(12, 260) * 100)
                kyc_tier = "Tier 3 (Merchant)" if "SME" in seg else "Tier 3 (Distributor)"
                mvol = float(rng.randint(15, 280) * 1_000)
                mspend = float(rng.randint(4, 95) * 100)
            else:
                biz = f"{person} (Retail)"
                display_name = person
                bal = float(rng.randint(12, 120) * 100)
                inflow = float(rng.randint(25, 95) * 100)
                emi = float(rng.choice([0, 0, 250, 450]))
                wallet_bal = float(rng.randint(4, 80) * 25)
                kyc_tier = "Tier 2 (Verified)"
                mvol = 0.0
                mspend = float(rng.randint(15, 110) * 10)

            dsr = round((emi / inflow) * 100.0, 2) if inflow > 0 else 0.0
            score = rng.randint(645, 845)
            tenure = rng.randint(6, 72)
            consent = rng.random() < 0.84
            loyalty = rng.choice(LOYALTY_TIERS)
            visits = rng.randint(4, 34)
            avg_basket = round(max(12.0, mspend / max(visits, 1)), 2)
            cats = rng.choice(CATEGORY_POOLS)
            alert = (
                f"Active {loyalty} member at {primary_store}"
                if rng.random() > 0.15
                else f"Replenishment priority flagged near {primary_store}"
            )
            customers_rows.append((
                cid,
                display_name,
                biz,
                seg,
                city,
                f"+1-555-{(100 + (idx % 899)):03d}-{(1000 + idx) % 10000:04d}",
                f"TAX-{(idx % 900) + 100}-{idx:04d}",
                f"ACC-{rng.choice(['SME', 'SAV', 'CORP'])}-{10000 + idx}",
                bal,
                tenure,
                inflow,
                emi,
                dsr,
                score,
                consent,
                loyalty,
                visits,
                mspend,
                avg_basket,
                primary_store,
                json.dumps(cats),
                alert,
            ))
            wallets_rows.append((f"WLT-{700000 + idx}", cid, wallet_bal, kyc_tier, mvol, "ACTIVE"))

        # 100 ERP Products
        products_rows = list(ERP_CATALOG_SEED)
        brands_info = [
            ("Harvest", "Horizon Grain Supply", "Baking Ingredients", "Bag"),
            ("RoastCo", "Pacific Beverage Group", "Beverages", "Case"),
            ("QuickBite", "Metro Foods Co.", "Packaged Foods", "Carton"),
            ("PantryPro", "Global Edible Oils", "Pantry Staples", "Carton"),
            ("FreshLine", "Central Commissary", "Ready-to-Eat", "Tray"),
            ("CarePlus", "MedSupply Direct", "Wellness", "Box"),
        ]
        items_desc = [
            "Whole Wheat Blend", "Premium Reserve", "Family Value Pack", "Gold Roast",
            "Spiced Kettle Mix", "Original Classic", "Oat & Honey", "Matcha Cold Brew",
            "Mineral Water Case", "Electrolyte Pack", "Daily Multivitamin", "Safety Refill Pack",
        ]
        for p_idx in range(13, 101):
            brand, supplier, cat, unit = brands_info[p_idx % len(brands_info)]
            sku = f"SKU-{brand[:3].upper()}-{p_idx:03d}"
            name = f"{brand} {items_desc[p_idx % len(items_desc)]} #{p_idx}"
            price = float(rng.randint(12, 110))
            products_rows.append((sku, name, brand, cat, unit, price, supplier))

        # 400 ERP Inventory rows
        inventory_rows = [
            ("INV-0001", "SKU-FLR-25", "Central Hub #14", "Singapore", 4, 15, "LOW_STOCK"),
            ("INV-0002", "SKU-FLR-50", "North Depot #02", "London", 6, 20, "CRITICAL"),
            ("INV-0003", "SKU-COF-30", "Metro Store #08", "Austin", 7, 18, "LOW_STOCK"),
            ("INV-0004", "SKU-NDL-24", "Kanto Mill DC", "Tokyo", 2, 25, "CRITICAL"),
            ("INV-0005", "SKU-TEA-24", "Ontario Regional Hub", "Toronto", 3, 15, "LOW_STOCK"),
            ("INV-0006", "SKU-VIT-10", "Alpine Supply DC", "Zurich", 1, 20, "CRITICAL"),
        ]
        seen_pairs = {
            ("SKU-FLR-25", "Central Hub #14"),
            ("SKU-FLR-50", "North Depot #02"),
            ("SKU-COF-30", "Metro Store #08"),
            ("SKU-NDL-24", "Kanto Mill DC"),
            ("SKU-TEA-24", "Ontario Regional Hub"),
            ("SKU-VIT-10", "Alpine Supply DC"),
        }
        for inv_idx in range(7, 401):
            for _ in range(30):
                prod = products_rows[rng.randrange(len(products_rows))]
                loc_name, loc_city = LOCATIONS[rng.randrange(len(LOCATIONS))]
                if (prod[0], loc_name) not in seen_pairs:
                    seen_pairs.add((prod[0], loc_name))
                    break
            reorder = rng.choice([10, 15, 20, 25, 30])
            roll = rng.random()
            if roll < 0.06:
                qty = rng.randint(1, max(2, reorder // 3))
                status = "CRITICAL"
            elif roll < 0.16:
                qty = rng.randint(max(3, reorder // 3), reorder - 1)
                status = "LOW_STOCK"
            else:
                qty = rng.randint(reorder + 5, reorder + 160)
                status = "OK"
            inventory_rows.append((f"INV-{inv_idx:04d}", prod[0], loc_name, loc_city, qty, reorder, status))

        # 600 ERP Purchase Orders
        po_rows = [
            ("PO-2026-1001", "CUST-1001", "Horizon Grain Supply", "Central Hub #14", "SKU-FLR-25", 260, 12_500.00, "PENDING_PAYMENT", "UNPAID", None, "Elena Vance", "ERP_PORTAL"),
            ("PO-2026-1002", "CUST-1002", "Horizon Grain Supply", "North Depot #02", "SKU-FLR-50", 90, 8_280.00, "OPEN", "UNPAID", None, "Marcus Chen", "ERP_PORTAL"),
            ("PO-2026-1003", "CUST-1005", "Global Edible Oils", "Brandenburg Hub", "SKU-OIL-05", 100, 3_850.00, "PENDING_PAYMENT", "UNPAID", None, "Sofia Morales", "ESB_XML_BRIDGE"),
            ("PO-2026-1004", "CUST-1008", "MedSupply Direct", "Alpine Supply DC", "SKU-VIT-10", 200, 3_800.00, "PENDING_PAYMENT", "UNPAID", None, "Oliver Laurent", "ERP_PORTAL"),
        ]
        po_statuses = ["DELIVERED", "DISPATCHED", "RECONCILED", "PENDING_PAYMENT", "OPEN"]
        for po_idx in range(1005, 1601):
            po_num = f"PO-2026-{po_idx}"
            cid = f"CUST-{rng.randint(1001, 1800)}"
            prod = products_rows[rng.randrange(len(products_rows))]
            loc_name, _ = LOCATIONS[rng.randrange(len(LOCATIONS))]
            qty = rng.randint(10, 120)
            amt = round(qty * prod[5], 2)
            st = rng.choices(po_statuses, weights=[40, 20, 18, 12, 10])[0]
            pay_st = "RECONCILED" if st in ("DELIVERED", "DISPATCHED", "RECONCILED") else "UNPAID"
            chan = rng.choice(["ERP_PORTAL", "ERP_PORTAL", "ESB_XML_BRIDGE", "POS_AUTO_REPLENISH"])
            po_rows.append((po_num, cid, prod[6], loc_name, prod[0], qty, amt, st, pay_st, None, f"Planner-{rng.randint(1, 12):02d}", chan))

        # 2,000 Payment Transactions
        wallet_by_cust = {w[1]: w[0] for w in wallets_rows}
        tx_rows = [
            ("TX-88412", "WLT-990144", "CUST-1001", "2026-12-15T03:15:00Z", "Horizon Grain Supply", 12_500.00, "B2B_TRANSFER", "PENDING_SETTLEMENT", "Stuck for 5 hours due to clearing gateway timeout; wallet debited, beneficiary not credited", "PO-2026-1001", False),
            ("TX-88390", "WLT-990144", "CUST-1001", "2026-12-14T17:40:00Z", "Central Hub #14 POS", 4_800.00, "MERCHANT_SETTLEMENT", "COMPLETED", "Daily bakery supply settlement", None, True),
            ("TX-88102", "WLT-882019", "CUST-1002", "2026-12-14T14:20:00Z", "North Depot #02 Clearing", 18_400.00, "MERCHANT_COLLECTION", "COMPLETED", "Weekly distributor settlement", None, True),
            ("TX-88015", "WLT-882019", "CUST-1002", "2026-12-12T10:05:00Z", "Horizon Grain Supply", 25_200.00, "B2B_SETTLEMENT", "COMPLETED", "Clean wire settlement", None, True),
            ("TX-88905", "WLT-554012", "CUST-1003", "2026-12-15T07:50:12Z", "Metro Store #08 POS", 185.00, "QR_PAYMENT", "DUPLICATE_SUSPECTED", "Charged twice within 8 seconds due to POS retry", None, False),
            ("TX-88904", "WLT-554012", "CUST-1003", "2026-12-15T07:50:04Z", "Metro Store #08 POS", 185.00, "QR_PAYMENT", "COMPLETED", "Original POS payment", None, True),
            ("TX-88950", "WLT-661204", "CUST-1004", "2026-12-15T04:10:00Z", "Metro Foods Co.", 6_400.00, "B2B_TRANSFER", "CLEARING_TIMEOUT", "Inter-bank clearing switch timed out after 3 hours", None, False),
            ("TX-88961", "WLT-661205", "CUST-1005", "2026-12-15T05:25:00Z", "Global Edible Oils", 3_850.00, "B2B_TRANSFER", "PENDING_SETTLEMENT", "Pending clearing confirmation for PO-2026-1003 (> 3 hours)", "PO-2026-1003", False),
            ("TX-88972", "WLT-661207", "CUST-1007", "2026-12-15T06:40:19Z", "Pacific Beverage Group", 4_200.00, "B2B_TRANSFER", "DUPLICATE_SUSPECTED", "Duplicate wire retry submitted within 12 seconds", None, False),
            ("TX-88985", "WLT-661208", "CUST-1008", "2026-12-15T08:05:00Z", "MedSupply Direct", 3_800.00, "B2B_TRANSFER", "COMPLETED", "Cleared wire ready to reconcile against PO-2026-1004", None, False),
        ]
        used_tx_ids = {t[0] for t in tx_rows}
        tx_statuses = ["COMPLETED", "PENDING_SETTLEMENT", "DUPLICATE_SUSPECTED", "CLEARING_TIMEOUT", "FAILED"]
        tx_seq = 89000
        for _ in range(1990):
            tx_seq += 1
            tx_id = f"TX-{tx_seq}"
            while tx_id in used_tx_ids:
                tx_seq += 1
                tx_id = f"TX-{tx_seq}"
            used_tx_ids.add(tx_id)
            cid = f"CUST-{rng.randint(1001, 1800)}"
            wid = wallet_by_cust[cid]
            ts = (base_dt - timedelta(minutes=rng.randint(5, 60 * 24 * 30))).isoformat().replace("+00:00", "Z")
            cp = rng.choice(COUNTERPARTIES)
            ttype = rng.choice(TX_TYPES)
            st = rng.choices(tx_statuses, weights=[78, 8, 5, 5, 4])[0]
            amt = float(rng.randint(2, 180) * (100 if ttype == "B2B_TRANSFER" else 15))
            note_map = {
                "COMPLETED": "Settled via instant clearing rail",
                "PENDING_SETTLEMENT": "Awaiting clearing batch confirmation (> 2 hrs)",
                "DUPLICATE_SUSPECTED": "POS retry detected within 30-second window",
                "CLEARING_TIMEOUT": "Upstream inter-bank switch timeout",
                "FAILED": "Insufficient merchant limit or cancelled by payer",
            }
            reconciled = st == "COMPLETED" and rng.random() < 0.75
            tx_rows.append((tx_id, wid, cid, ts, cp, amt, ttype, st, note_map[st], None, reconciled))

        # 400 Loan Applications
        loan_rows = [
            ("LN-2026-441", "CUST-1002", 95_000.00, 36, 3_400.00, 27.50, "Working capital for seasonal raw material stock & regional distribution hubs", "PENDING_PRE_CHECK", None, None),
            ("LN-2026-442", "CUST-1004", 160_000.00, 24, 7_450.00, 49.80, "Rapid warehouse expansion (exceeds 40% DSR cap — tests policy rejection/review)", "PENDING_PRE_CHECK", None, None),
            ("LN-2026-443", "CUST-1006", 60_000.00, 36, 1_920.00, 20.88, "Cold-chain fleet lease and automated refrigeration upgrade", "PENDING_PRE_CHECK", None, None),
        ]
        cust_lookup = {c[0]: c for c in customers_rows}
        used_loan_custs = {"CUST-1002", "CUST-1004", "CUST-1006"}
        loan_statuses = ["PENDING_PRE_CHECK", "PRE_APPROVED", "APPROVED", "UNDER_REVIEW", "DECLINED"]
        for l_idx in range(444, 841):
            app_id = f"LN-2026-{l_idx}"
            cid = f"CUST-{rng.randint(1009, 1800)}"
            while cid in used_loan_custs and len(used_loan_custs) < 650:
                cid = f"CUST-{rng.randint(1009, 1800)}"
            used_loan_custs.add(cid)
            c = cust_lookup[cid]
            req_amt = float(rng.randint(15, 200) * 1_000)
            tenure = rng.choice([12, 24, 36, 48])
            new_emi = round(req_amt / tenure * 1.12, 2)
            inflow = max(1.0, float(c[10]))
            proj_dsr = min(68.0, round(((float(c[11]) + new_emi) / inflow) * 100.0, 2))
            st = rng.choices(loan_statuses, weights=[32, 25, 25, 12, 6])[0]
            tier = "Tier A Low Risk" if proj_dsr <= 30 and c[13] >= 750 else ("Tier B Standard" if proj_dsr <= 40 else "Tier C Review")
            loan_rows.append((app_id, cid, req_amt, tenure, new_emi, proj_dsr, rng.choice(LOAN_PURPOSES), st, tier if st in ("PRE_APPROVED", "APPROVED") else None, "Automated credit rule check complete" if st != "PENDING_PRE_CHECK" else None))

        # 500 Insurance Policies
        policy_rows = [
            ("POL-EDU-7712", "CUST-1001", "Education Saver Plan", 30_000.00, 950.00, "ACTIVE", "NONE"),
            ("POL-KM-3309", "CUST-1002", "Key-Person Protection", 150_000.00, 3_800.00, "ACTIVE", "NONE"),
            ("POL-LAP-4401", "CUST-1006", "Business Owner Continuity Plan", 75_000.00, 1_750.00, "LAPSED", "NONE"),
            ("POL-CLM-5502", "CUST-1007", "Family Shield Term Cover", 50_000.00, 1_200.00, "ACTIVE", "CLM-2026-704 (IN_REVIEW)"),
            ("POL-CORP-6601", "CUST-1008", "Key-Person Protection", 150_000.00, 3_800.00, "ACTIVE", "NONE"),
        ]
        for p_idx in range(1001, 1496):
            cid = f"CUST-{rng.randint(1009, 1800)}"
            plan_name, sum_ass, prem = rng.choice(INSURANCE_PLANS)
            st = rng.choices(["ACTIVE", "LAPSED", "PENDING_RENEWAL"], weights=[85, 8, 7])[0]
            claims = "NONE" if rng.random() > 0.08 else f"CLM-2026-{rng.randint(100, 999)} (IN_REVIEW)"
            policy_rows.append((f"POL-INS-{p_idx}", cid, plan_name, sum_ass, prem, st, claims))

        with conn.cursor() as cur:
            cur.executemany(
                """
                INSERT INTO customers (
                    customer_id, customer_name, business_name, segment, city, phone,
                    tax_id_masked, bank_account_id, balance_usd, account_tenure_months,
                    avg_monthly_inflow_usd, existing_loan_emi_usd, current_dsr_percent,
                    credit_score, group_data_consent, loyalty_tier, monthly_visits,
                    monthly_spend_usd, avg_basket_usd, primary_store, top_categories_json,
                    stock_or_ops_alert
                ) VALUES (
                    %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s::jsonb, %s
                )
                """,
                customers_rows,
            )
            cur.executemany(
                "INSERT INTO payment_wallets (wallet_id, customer_id, balance_usd, kyc_tier, monthly_merchant_volume_usd, status) VALUES (%s, %s, %s, %s, %s, %s)",
                wallets_rows,
            )
            cur.executemany(
                "INSERT INTO erp_products (sku, name, brand, category, unit, unit_price_usd, supplier) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                products_rows,
            )
            cur.executemany(
                "INSERT INTO erp_inventory (inventory_id, sku, location_name, city, stock_qty, reorder_point, status) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                inventory_rows,
            )
            cur.executemany(
                "INSERT INTO erp_purchase_orders (po_number, customer_id, supplier, store_location, sku, quantity, total_amount_usd, status, payment_status, linked_tx_id, requested_by, source_channel) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                po_rows,
            )
            cur.executemany(
                "INSERT INTO payment_transactions (transaction_id, wallet_id, customer_id, timestamp, counterparty, amount_usd, tx_type, status, note, erp_po_number, reconciled) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                tx_rows,
            )
            cur.executemany(
                "INSERT INTO loan_applications (application_id, customer_id, requested_amount_usd, tenure_months, estimated_new_emi_usd, projected_dsr_percent, purpose, status, risk_tier, rationale) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                loan_rows,
            )
            cur.executemany(
                "INSERT INTO insurance_policies (policy_id, customer_id, plan_name, sum_assured_usd, premium_annual_usd, status, open_claims) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                policy_rows,
            )
        conn.commit()

    return {
        "seeded": 1,
        "customers": len(customers_rows),
        "payment_wallets": len(wallets_rows),
        "payment_transactions": len(tx_rows),
        "erp_products": len(products_rows),
        "erp_inventory": len(inventory_rows),
        "erp_purchase_orders": len(po_rows),
        "loan_applications": len(loan_rows),
        "insurance_policies": len(policy_rows),
    }

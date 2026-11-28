"""Transactional entitlement, usage and reconciliation storage."""

import hashlib
import json
import os
import time
from decimal import Decimal

from sqlalchemy import (Column, Float, Integer, MetaData, String, Table, Text,
                        create_engine, delete, insert, inspect, select, update)

from plans import PLANS, PAID_PLAN_IDS, PURCHASABLE_PLAN_IDS

metadata = MetaData()
accounts = Table("premium_accounts", metadata,
    Column("uid", String(128), primary_key=True), Column("expires", Float, nullable=False, default=0),
    Column("origin", String(64)), Column("plan", String(16), nullable=False, default='free'))
usage = Table("premium_usage", metadata,
    Column("key", String(256), primary_key=True), Column("count", Integer, nullable=False))
replies = Table("premium_replies", metadata,
    Column("id", String(64), primary_key=True), Column("uid", String(128), nullable=False),
    Column("text", Text, nullable=False), Column("expires", Float, nullable=False))
orders = Table("premium_orders", metadata,
    Column("id", String(64), primary_key=True), Column("uid", String(128), nullable=False),
    Column("idem", String(64), unique=True, nullable=False),
    Column("amount", String(20), nullable=False), Column("subscription", String(128)),
    Column("plan", String(16), nullable=False, default='free'),
    Column("token", Text), Column("state", String(32), nullable=False),
    Column("slot", String(128), unique=True),
    Column("created", Float, nullable=False))
razorpay_events = Table("razorpay_webhook_events", metadata,
    Column("event_id", String(128), primary_key=True),
    Column("payment_id", String(128), unique=True),
    Column("subscription_id", String(128), nullable=False),
    Column("event_type", String(48), nullable=False),
    Column("received", Float, nullable=False))
coach_assignments = Table("coach_assignments", metadata,
    Column("client_uid", String(128), primary_key=True),
    Column("coach_uid", String(128), nullable=False),
    Column("assigned_at", Float, nullable=False))
coach_consents = Table("coach_consents", metadata,
    Column("client_uid", String(128), primary_key=True),
    Column("shared", Integer, nullable=False, default=0),
    Column("updated_at", Float, nullable=False))
coach_checkins = Table("coach_checkins", metadata,
    Column("client_uid", String(128), primary_key=True),
    Column("sleep_hours", Float), Column("movement_minutes", Integer),
    Column("stress", Integer), Column("updated_at", Float, nullable=False))
coach_audit = Table("coach_audit", metadata,
    Column("id", String(64), primary_key=True), Column("actor_uid", String(128), nullable=False),
    Column("client_uid", String(128), nullable=False), Column("action", String(40), nullable=False),
    Column("created_at", Float, nullable=False))


class Store:
    def __init__(self, url):
        if os.getenv("K_SERVICE") and not url.startswith("postgresql"):
            raise ValueError("Cloud billing requires durable PostgreSQL, not container SQLite")
        self.engine = create_engine(url, pool_pre_ping=True)
        metadata.create_all(self.engine)
        # Additive migration: legacy rows fail closed rather than acquiring a paid tier.
        for table in (accounts, orders):
            if 'plan' not in {column['name'] for column in inspect(self.engine).get_columns(table.name)}:
                statement = ('ALTER TABLE premium_accounts ADD COLUMN plan VARCHAR(16) NOT NULL DEFAULT \'free\''
                             if table is accounts else
                             'ALTER TABLE premium_orders ADD COLUMN plan VARCHAR(16) NOT NULL DEFAULT \'free\'')
                with self.engine.begin() as conn:
                    conn.exec_driver_sql(statement)
        # Coach platform tables and the one-time legacy coach migration (additive only).
        from platform_store import init_platform
        init_platform(self.engine)

    def active(self, uid):
        return self.plan_id(uid) in PAID_PLAN_IDS

    def plan_id(self, uid):
        with self.engine.connect() as conn:
            row = conn.execute(select(accounts.c.expires, accounts.c.plan).where(accounts.c.uid == uid)).first()
        return row.plan if row and row.expires > time.time() and row.plan in PAID_PLAN_IDS else 'free'

    def usage_counts(self, uid):
        month = time.strftime('%Y-%m', time.gmtime())
        with self.engine.connect() as conn:
            return {kind:conn.execute(select(usage.c.count).where(
                usage.c.key == f'{uid}:{kind}:{month}')).scalar() or 0 for kind in ('ai','voice')}

    def reserve(self, uid, kind, limit):
        if not self.active(uid):
            return False
        # A conditional atomic update prevents concurrent requests overspending a unit.
        key = f"{uid}:{kind}:{time.strftime('%Y-%m', time.gmtime())}"
        from sqlalchemy.exc import IntegrityError
        try:
            with self.engine.begin() as conn:
                conn.execute(insert(usage).values(key=key, count=0))
        except IntegrityError:
            pass
        with self.engine.begin() as conn:
            return conn.execute(update(usage).where(usage.c.key == key, usage.c.count < limit)
                                .values(count=usage.c.count + 1)).rowcount == 1

    def reserve_coach_draft(self, uid, limit):
        key = f"coach:{uid}:ai:{time.strftime('%Y-%m', time.gmtime())}"
        from sqlalchemy.exc import IntegrityError
        try:
            with self.engine.begin() as conn:
                conn.execute(insert(usage).values(key=key, count=0))
        except IntegrityError:
            pass
        with self.engine.begin() as conn:
            return conn.execute(update(usage).where(usage.c.key == key,
                usage.c.count < limit).values(count=usage.c.count + 1)).rowcount == 1

    def save_reply(self, uid, response_id, text):
        with self.engine.begin() as conn:
            conn.execute(delete(replies).where(replies.c.expires < time.time()))
            conn.execute(insert(replies).values(id=response_id, uid=uid, text=text,
                                                expires=time.time() + 86400))

    def reply(self, uid, response_id):
        with self.engine.connect() as conn:
            return conn.execute(select(replies.c.text).where(
                replies.c.uid == uid, replies.c.id == response_id,
                replies.c.expires > time.time())).scalar()

    def order(self, uid, order_id):
        with self.engine.connect() as conn:
            row = conn.execute(select(orders).where(orders.c.uid == uid,
                                                    orders.c.id == order_id)).mappings().first()
            return dict(row) if row else None

    def begin_order(self, uid, idem, amount, order_id, plan='plus'):
        if plan not in PURCHASABLE_PLAN_IDS or amount != PLANS[plan]['amount_inr']:
            raise ValueError('Unknown plan, unavailable plan or price mismatch')
        digest = hashlib.sha256(json.dumps([uid, idem]).encode()).hexdigest()
        from sqlalchemy.exc import IntegrityError
        try:
            with self.engine.begin() as conn:
                conn.execute(insert(orders).values(id=order_id, uid=uid, idem=digest,
                    amount=amount, plan=plan, state="creating", slot=uid, created=time.time()))
            return self.order(uid, order_id), True
        except IntegrityError:
            with self.engine.connect() as conn:
                old = conn.execute(select(orders).where(
                    (orders.c.idem == digest) | (orders.c.slot == uid))).mappings().first()
                if old is None:
                    raise ValueError("Checkout conflict")
                if old['plan'] != plan or old['amount'] != amount:
                    raise ValueError('Another plan checkout already exists; reconcile or cancel it first')
                return dict(old), False

    def attach(self, uid, order_id, subscription, token):
        with self.engine.begin() as conn:
            conn.execute(update(orders).where(orders.c.uid == uid, orders.c.id == order_id,
                         orders.c.state == "creating").values(subscription=subscription,
                         token=token, state="pending"))

    def grant(self, uid, order_id):
        # Grant only once even if a callback and a client reconciliation race.
        from sqlalchemy.exc import IntegrityError
        try:
            with self.engine.begin() as conn:
                conn.execute(insert(accounts).values(uid=uid, expires=0))
        except IntegrityError:
            pass
        with self.engine.begin() as conn:
            row = conn.execute(select(orders).where(orders.c.uid == uid,
                orders.c.id == order_id).with_for_update()).mappings().one()
            if row["state"] != "pending":
                return False
            if row['plan'] not in PAID_PLAN_IDS or row['amount'] != PLANS[row['plan']]['amount_inr']:
                return False
            changed = conn.execute(update(orders).where(orders.c.id == order_id,
                orders.c.state == "pending").values(state="paid", token=None, slot=None)).rowcount
            if changed != 1:
                return False
            expiry = conn.execute(select(accounts.c.expires).where(accounts.c.uid == uid)
                                  .with_for_update()).scalar_one()
            # Explicit 30-day staging access, not a claim about a calendar billing cycle.
            conn.execute(update(accounts).where(accounts.c.uid == uid).values(
                expires=max(expiry, time.time()) + 30 * 86400, origin=order_id, plan=row['plan']))
            return True

    def reject(self, uid, order_id):
        with self.engine.begin() as conn:
            conn.execute(update(orders).where(orders.c.uid == uid, orders.c.id == order_id,
                orders.c.state == 'creating').values(state='failed', slot=None, token=None))

    def cancel(self, uid, order_id):
        with self.engine.begin() as conn:
            conn.execute(update(orders).where(orders.c.uid == uid, orders.c.id == order_id)
                         .values(state="cancelled", token=None, slot=None))
            conn.execute(update(accounts).where(accounts.c.uid == uid,
                         accounts.c.origin == order_id).values(expires=0))

    def process_razorpay_event(self, event_id, payment_id, subscription_id,
                               event_type, amount_paise=None, currency=None,
                               payment_status=None, current_end=None):
        """Deduplicate signed provider events and grant only for captured charges."""
        now = time.time()
        with self.engine.begin() as conn:
            if conn.execute(select(razorpay_events.c.event_id).where(
                    razorpay_events.c.event_id == event_id)).first():
                return "duplicate"
            if payment_id and conn.execute(select(razorpay_events.c.event_id).where(
                    razorpay_events.c.payment_id == payment_id)).first():
                return "duplicate"
            row = conn.execute(select(orders).where(
                orders.c.subscription == subscription_id).with_for_update()).mappings().first()
            if not row:
                return "unmatched"
            conn.execute(insert(razorpay_events).values(event_id=event_id,
                payment_id=payment_id, subscription_id=subscription_id,
                event_type=event_type, received=now))
            if event_type == "subscription.cancelled":
                conn.execute(update(orders).where(orders.c.id == row["id"]).values(
                    state="cancelled", token=None, slot=None))
                return "cancelled"
            if event_type != "subscription.charged":
                return "ignored"
            expected_paise = int(Decimal(row["amount"]) * 100)
            if (not payment_id or payment_status != "captured" or currency != "INR" or
                    amount_paise != expected_paise or row["plan"] not in PAID_PLAN_IDS):
                return "mismatch"
            if row["state"] not in {"pending", "paid", "cancelled"}:
                return "ignored"
            if not conn.execute(select(accounts.c.uid).where(accounts.c.uid == row["uid"])).first():
                conn.execute(insert(accounts).values(uid=row["uid"], expires=0, plan="free"))
            account = conn.execute(select(accounts.c.expires).where(
                accounts.c.uid == row["uid"]).with_for_update()).first()
            expiry = float(current_end or 0)
            if expiry <= now or expiry > now + 45 * 86400:
                expiry = now + 30 * 86400
            conn.execute(update(accounts).where(accounts.c.uid == row["uid"]).values(
                expires=max(float(account.expires or 0), expiry), origin=row["id"], plan=row["plan"]))
            conn.execute(update(orders).where(orders.c.id == row["id"]).values(
                state="paid", token=None, slot=None))
            return "granted"

    def mark_razorpay_cancel_scheduled(self, uid, order_id, subscription_id):
        with self.engine.begin() as conn:
            changed = conn.execute(update(orders).where(
                orders.c.uid == uid, orders.c.id == order_id,
                orders.c.subscription == subscription_id,
                orders.c.state.in_(("pending", "paid", "cancel_scheduled")))
                .values(state="cancel_scheduled", token=None, slot=None)).rowcount
        return changed == 1

    def clear_replies(self, uid):
        with self.engine.begin() as conn:
            conn.execute(delete(replies).where(replies.c.uid == uid))

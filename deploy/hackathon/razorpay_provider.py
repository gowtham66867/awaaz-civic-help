"""Razorpay subscription adapter. This app deliberately supports test keys only."""

import hashlib
import hmac
import json
import re

import httpx

BASE_URL = "https://api.razorpay.com/v1"
MAX_RESPONSE_BYTES = 128 * 1024


class RazorpayTestProvider:
    def __init__(self, key_id, key_secret, webhook_secret, plan_ids, transport=None):
        if not isinstance(key_id, str) or not re.fullmatch(r"rzp_test_[A-Za-z0-9]+", key_id):
            raise ValueError("Razorpay test key required")
        if not isinstance(key_secret, str) or not key_secret:
            raise ValueError("Razorpay test secret required")
        if not isinstance(webhook_secret, str) or not webhook_secret:
            raise ValueError("Razorpay webhook secret required")
        if not isinstance(plan_ids, dict) or not plan_ids.get("plus"):
            raise ValueError("A Razorpay test plan is required")
        self.key_id = key_id
        self._key_secret = key_secret
        self._webhook_secret = webhook_secret
        self.plan_ids = dict(plan_ids)
        self._transport = transport

    async def _request(self, method, path, body=None):
        try:
            async with httpx.AsyncClient(base_url=BASE_URL, timeout=10,
                    follow_redirects=False, transport=self._transport,
                    auth=(self.key_id, self._key_secret)) as client:
                async with client.stream(method, path, json=body) as response:
                    if response.status_code not in (200, 201):
                        raise ValueError("Razorpay test API rejected the request")
                    content = bytearray()
                    async for chunk in response.aiter_bytes():
                        content.extend(chunk)
                        if len(content) > MAX_RESPONSE_BYTES:
                            raise ValueError("Razorpay response too large")
        except ValueError:
            raise
        except httpx.HTTPError:
            raise ValueError("Razorpay test API is unavailable") from None
        try:
            data = json.loads(content)
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise ValueError("Malformed Razorpay response") from None
        if not isinstance(data, dict):
            raise ValueError("Malformed Razorpay response")
        return data

    async def create_subscription(self, plan_id, reference, expected_amount_paise):
        provider_plan = self.plan_ids.get(plan_id)
        if not provider_plan:
            raise ValueError("This tier has no configured Razorpay test plan")
        plan = await self._request("GET", f"/plans/{provider_plan}")
        item = plan.get("item") or {}
        if (item.get("amount") != expected_amount_paise or item.get("currency") != "INR" or
                plan.get("period") != "monthly" or plan.get("interval") != 1):
            raise ValueError("Razorpay plan does not match the approved monthly INR price")
        data = await self._request("POST", "/subscriptions", {
            "plan_id": provider_plan,
            "total_count": 12,
            "quantity": 1,
            "customer_notify": 1,
            "notes": {"hw_reference": reference},
        })
        sub_id = data.get("id")
        if not isinstance(sub_id, str) or not sub_id.startswith("sub_"):
            raise ValueError("Malformed Razorpay subscription")
        if data.get("plan_id") != provider_plan:
            raise ValueError("Razorpay subscription plan mismatch")
        return {"id": sub_id, "short_url": data.get("short_url")}

    def verify_checkout_signature(self, payment_id, subscription_id, signature):
        if not all(isinstance(v, str) and v for v in (payment_id, subscription_id, signature)):
            return False
        expected = hmac.new(self._key_secret.encode(),
            f"{payment_id}|{subscription_id}".encode(), hashlib.sha256).hexdigest()
        return hmac.compare_digest(expected, signature)

    def verify_webhook_signature(self, raw_body, signature):
        if not isinstance(signature, str) or not re.fullmatch(r"[0-9a-fA-F]{64}", signature):
            return False
        expected = hmac.new(self._webhook_secret.encode(), raw_body, hashlib.sha256).hexdigest()
        return hmac.compare_digest(expected, signature)

    async def cancel(self, subscription_id):
        if not isinstance(subscription_id, str) or not subscription_id.startswith("sub_"):
            raise ValueError("Invalid subscription")
        result = await self._request("POST", f"/subscriptions/{subscription_id}/cancel", {"cancel_at_cycle_end": 1})
        if result.get("id") != subscription_id:
            raise ValueError("Razorpay cancellation could not be confirmed")
        return result

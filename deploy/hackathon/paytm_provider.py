from __future__ import annotations

from collections.abc import Mapping
from datetime import datetime, timedelta, timezone
from decimal import Decimal, InvalidOperation
import json
import re
import time
from typing import Any
from urllib.parse import urlparse
import uuid

import httpx
import paytmchecksum

STAGING_BASE_URL = "https://securestage.paytmpayments.com"
MAX_RESPONSE_BYTES = 128 * 1024
MAX_AMOUNT = Decimal("100000.00")
REQUEST_TIMEOUT = httpx.Timeout(10.0)
IST = timezone(timedelta(hours=5, minutes=30))
AMOUNT_RE = re.compile(r"^(?:0|[1-9]\d*)\.\d{2}$")
CUST_ID_SANITIZE_RE = re.compile(r"[^a-zA-Z0-9_]")


class PaytmRejected(ValueError):
    """An explicit create rejection, rather than an ambiguous timeout."""


def _require_non_empty(value: Any, name: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"Invalid {name}")
    return value.strip()


def _validate_callback_url(url: Any) -> str:
    if not isinstance(url, str) or not url:
        raise ValueError("Invalid callback_url")
    parsed = urlparse(url)
    if (
        parsed.scheme != "https"
        or not parsed.hostname
        or parsed.query
        or parsed.fragment
        or parsed.username is not None
        or parsed.password is not None
    ):
        raise ValueError("Invalid callback_url")
    return url


def _validate_amount(amount: Any) -> str:
    if not isinstance(amount, str) or not AMOUNT_RE.fullmatch(amount):
        raise ValueError("Invalid amount")
    try:
        dec = Decimal(amount)
    except InvalidOperation:
        raise ValueError("Invalid amount") from None
    if dec <= Decimal("0.00") or dec > MAX_AMOUNT:
        raise ValueError("Invalid amount")
    return amount


def _is_success_result(result_info: Any) -> bool:
    if not isinstance(result_info, dict):
        return False
    return (
        result_info.get("resultStatus") in {"S", "SUCCESS", "TXN_SUCCESS"}
        or result_info.get("status") == "SUCCESS"
    )


class PaytmStagingProvider:
    def __init__(
        self,
        mid: str,
        merchant_key: str,
        callback_url: str,
        client_id: str,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        self._mid = _require_non_empty(mid, "mid")
        self._merchant_key = _require_non_empty(merchant_key, "merchant_key")
        self._callback_url = _validate_callback_url(callback_url)
        self._client_id = _require_non_empty(client_id, "client_id")
        self._transport = transport

    async def _post(
        self,
        path: str,
        body: dict[str, Any],
        head_extra: dict[str, Any] | None = None,
        params: dict[str, str] | None = None,
    ) -> dict[str, Any]:
        body_str = json.dumps(body, separators=(",", ":"), ensure_ascii=False)
        try:
            signature = paytmchecksum.generateSignature(body_str, self._merchant_key)
        except Exception:
            raise ValueError("Provider request signing failed") from None
        head = {**(head_extra or {}), "signature": signature}
        head_str = json.dumps(head, separators=(",", ":"), ensure_ascii=False)
        payload = f'{{"head":{head_str},"body":{body_str}}}'.encode("utf-8")

        try:
            async with httpx.AsyncClient(
                base_url=STAGING_BASE_URL,
                timeout=REQUEST_TIMEOUT,
                follow_redirects=False,
                transport=self._transport,
            ) as client:
                async with client.stream(
                    "POST",
                    path,
                    params=params,
                    content=payload,
                    headers={"Content-Type": "application/json"},
                ) as resp:
                    if resp.status_code != 200:
                        raise ValueError("Provider request failed")
                    buf = bytearray()
                    async for chunk in resp.aiter_bytes():
                        buf.extend(chunk)
                        if len(buf) > MAX_RESPONSE_BYTES:
                            raise ValueError("Provider response too large")
        except ValueError:
            raise
        except httpx.HTTPError:
            raise ValueError("Provider request failed") from None

        try:
            data = json.loads(buf.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise ValueError("Malformed provider response") from None
        if not isinstance(data, dict) or not isinstance(data.get("body"), dict):
            raise ValueError("Malformed provider response")
        return data["body"]

    async def create(self, order_id: str, customer_id: str, amount: str) -> dict[str, Any]:
        order_id = _require_non_empty(order_id, "order_id")
        raw_cust_id = _require_non_empty(customer_id, "customer_id")
        amount_str = _validate_amount(amount)
        safe_cust_id = CUST_ID_SANITIZE_RE.sub("_", raw_cust_id)
        now_ist = datetime.now(IST)
        start_date = now_ist.strftime("%Y-%m-%d")
        expiry_date = (now_ist + timedelta(days=365)).strftime("%Y-%m-%d")
        trace_id = uuid.uuid4().hex

        body: dict[str, Any] = {
            "requestType": "NATIVE_SUBSCRIPTION",
            "mid": self._mid,
            "orderId": order_id,
            "websiteName": "WEBSTAGING",
            "txnAmount": {"value": amount_str, "currency": "INR"},
            "subscriptionPaymentMode": "UPI",
            "subscriptionAmountType": "FIX",
            "subscriptionMaxAmount": amount_str,
            "subscriptionFrequency": "1",
            "subscriptionFrequencyUnit": "MONTH",
            "subscriptionStartDate": start_date,
            "subscriptionExpiryDate": expiry_date,
            "subscriptionGraceDays": "3",
            "subscriptionEnableRetry": "0",
            "autoRenewal": False,
            "userInfo": {"custId": safe_cust_id},
            "callbackUrl": self._callback_url,
        }
        head_extra = {
            "clientId": self._client_id,
            "channelId": "WEB",
            "version": "v1",
            "requestTimestamp": str(int(time.time() * 1000)),
        }
        resp_body = await self._post(
            "/subscription/create",
            body,
            head_extra=head_extra,
            params={"mid": self._mid, "orderId": order_id, "traceId": trace_id},
        )
        if not _is_success_result(resp_body.get("resultInfo")):
            raise PaytmRejected("Provider create rejected")
        txn_token = resp_body.get("txnToken")
        subs_id = resp_body.get("subscriptionId")
        if not isinstance(txn_token, str) or not txn_token.strip():
            raise ValueError("Malformed provider response")
        if not isinstance(subs_id, str) or not subs_id.strip():
            raise ValueError("Malformed provider response")
        return resp_body

    async def status(self, order_id: str, subscription_id: str) -> dict[str, Any]:
        order_id = _require_non_empty(order_id, "order_id")
        subscription_id = _require_non_empty(subscription_id, "subscription_id")
        mandate = await self._post(
            "/subscription/checkStatus",
            {"mid": self._mid, "subsId": subscription_id},
            head_extra={"tokenType": "AES"},
        )
        if not _is_success_result(mandate.get("resultInfo")):
            raise ValueError("Provider mandate status failed")
        payment = await self._post(
            "/v3/order/status",
            {"mid": self._mid, "orderId": order_id},
        )
        if not isinstance(payment.get("resultInfo"), dict):
            raise ValueError("Malformed payment status")
        return {"mandate": mandate, "payment": payment}

    async def recover(self, order_id: str, customer_id: str) -> str:
        result = await self._post('/subscription/checkStatus',
            {'mid':self._mid, 'orderId':order_id, 'custId':customer_id},
            head_extra={'tokenType':'AES'})
        if not _is_success_result(result.get('resultInfo')) or not isinstance(result.get('subsId'),str):
            raise ValueError('Checkout needs merchant reconciliation')
        return result['subsId']

    async def cancel(self, subscription_id: str) -> dict[str, Any]:
        subscription_id = _require_non_empty(subscription_id, "subscription_id")
        resp_body = await self._post(
            "/subscription/cancel",
            {"mid": self._mid, "subscriptionId": subscription_id, "subsId": subscription_id},
            head_extra={"tokenType": "AES"},
            params={"mid": self._mid, "subscriptionId": subscription_id},
        )
        if not _is_success_result(resp_body.get("resultInfo")):
            raise ValueError("Provider cancel failed")
        return resp_body

    def verify_callback(self, params: Mapping[str, Any]) -> bool:
        if not isinstance(params, Mapping):
            return False
        checksum = params.get("CHECKSUMHASH")
        if not isinstance(checksum, str) or not checksum:
            return False
        if any(not isinstance(k, str) or not isinstance(v, str) for k,v in params.items()):
            return False
        filtered = {
            k: v
            for k, v in params.items()
            if k != "CHECKSUMHASH" and isinstance(k, str) and isinstance(v, str)
        }
        try:
            return bool(paytmchecksum.verifySignature(filtered, self._merchant_key, checksum))
        except Exception:
            return False

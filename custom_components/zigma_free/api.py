"""Authenticated client for the Zigma Free local HTTP API."""

from __future__ import annotations

import asyncio
from typing import Any

import aiohttp


class ZigmaApiError(Exception):
    """Base API error."""


class ZigmaAuthenticationError(ZigmaApiError):
    """The robot rejected the configured access key."""


class ZigmaLocalApi:
    """Small async client for the local robot endpoints."""

    def __init__(
        self,
        session: aiohttp.ClientSession,
        host: str,
        port: int,
        access_key: str,
    ) -> None:
        self._session = session
        self._base_url = f"http://{host}:{port}"
        self._map_cache: tuple[str, dict[str, Any]] | None = None
        self._headers = {"Authorization": f"Bearer {access_key}"}

    async def _request(
        self, method: str, path: str, payload: dict[str, Any] | None = None
    ) -> dict[str, Any]:
        headers = {**self._headers, "X-Zigma-Request": "1"}
        is_map = method == "GET" and path == "/api/map"
        cached = self._map_cache if is_map else None
        if cached:
            headers["If-None-Match"] = cached[0]
        kwargs: dict[str, Any] = {"headers": headers, "timeout": aiohttp.ClientTimeout(total=8)}
        if payload is not None:
            kwargs["json"] = payload
        try:
            async with self._session.request(
                method, f"{self._base_url}{path}", **kwargs
            ) as response:
                if response.status == 401:
                    raise ZigmaAuthenticationError("Robot rejected the access key")
                if response.status == 304:
                    if cached:
                        return cached[1]
                    raise ZigmaApiError(f"Unexpected HTTP 304 for {path}")
                if response.status >= 400:
                    detail = await response.text()
                    raise ZigmaApiError(
                        f"{method} {path} returned HTTP {response.status}: {detail[:200]}"
                    )
                try:
                    result = await response.json()
                except (aiohttp.ContentTypeError, ValueError) as err:
                    raise ZigmaApiError(f"{method} {path} did not return JSON") from err
                if not isinstance(result, dict):
                    raise ZigmaApiError(f"{method} {path} returned an unexpected payload")
                if is_map:
                    tag = response.headers.get("ETag")
                    self._map_cache = (tag, result) if tag else None
                return result
        except ZigmaApiError:
            raise
        except (aiohttp.ClientError, asyncio.TimeoutError) as err:
            raise ZigmaApiError(f"Could not reach the robot at {self._base_url}") from err

    async def async_get_status(self) -> dict[str, Any]:
        """Fetch robot status."""
        return await self._request("GET", "/api/status")

    async def async_get_map(self) -> dict[str, Any]:
        """Fetch the current map grid."""
        return await self._request("GET", "/api/map")

    async def async_get_laser(self) -> dict[str, Any]:
        """Fetch the robot's current 360-degree laser scan."""
        return await self._request("GET", "/api/laser")

    async def async_get_schedules(self) -> dict[str, Any]:
        """Fetch the robot's configured schedules."""
        return await self._request("GET", "/api/schedules")

    async def async_get_settings(self) -> dict[str, Any]:
        """Fetch editable robot settings, including speaker volume."""
        return await self._request("GET", "/api/settings")

    async def async_set_setting(self, action: str, value: Any) -> dict[str, Any]:
        """Change one setting through the robot's validated settings API."""
        return await self._request(
            "PUT", "/api/settings", {"action": action, "value": value}
        )

    async def async_put_schedules(self, items: list[dict[str, Any]]) -> dict[str, Any]:
        """Replace schedules with the supplied validated schedule list."""
        return await self._request("PUT", "/api/schedules", {"items": items})

    async def async_send_command(self, action: str, **parameters: Any) -> dict[str, Any]:
        """Dispatch an action; success means accepted by the local agent."""
        return await self._request(
            "POST", "/api/commands", {"action": action, **parameters}
        )

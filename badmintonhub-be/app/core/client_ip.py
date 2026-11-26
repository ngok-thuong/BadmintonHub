"""Real client address behind a reverse proxy (SECURITY_REVIEW O-1).

``X-Forwarded-For`` is attacker-controlled except for the hops our own proxies appended, so it
is only read when the direct peer is in ``TRUSTED_PROXIES``; the client is then the rightmost
hop that is not a trusted proxy. With ``TRUSTED_PROXIES`` empty (the default) the header is
ignored and the peer address is the client.
"""

import ipaddress
from functools import lru_cache

from starlette.requests import HTTPConnection

from app.core.config import settings

IPNetwork = ipaddress.IPv4Network | ipaddress.IPv6Network
IPAddress = ipaddress.IPv4Address | ipaddress.IPv6Address


@lru_cache(maxsize=8)
def parse_networks(raw: str) -> tuple[IPNetwork, ...]:
    """``"10.0.0.0/8, 192.0.2.7"`` -> networks. Raises ValueError on a malformed entry, so a
    typo in the deploy config fails loudly instead of silently trusting nobody."""
    return tuple(ipaddress.ip_network(p.strip(), strict=False) for p in raw.split(",") if p.strip())


def _parse_ip(value: str) -> IPAddress | None:
    try:
        ip = ipaddress.ip_address(value.strip())
    except ValueError:
        return None
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped is not None:
        return ip.ipv4_mapped
    return ip


def _trusted(ip: IPAddress, networks: tuple[IPNetwork, ...]) -> bool:
    return any(ip.version == n.version and ip in n for n in networks)


def resolve_client_ip(
    peer: str | None, forwarded_for: list[str], trusted: tuple[IPNetwork, ...]
) -> str | None:
    """Pure core of :func:`client_ip` (``forwarded_for`` = every X-Forwarded-For header)."""
    if peer is None:
        return None
    peer_ip = _parse_ip(peer)
    if peer_ip is None or not trusted or not _trusted(peer_ip, trusted):
        return str(peer_ip) if peer_ip is not None else peer
    hops = [h for header in forwarded_for for h in header.split(",") if h.strip()]
    client = peer_ip
    for hop in reversed(hops):
        ip = _parse_ip(hop)
        if ip is None:
            break  # garbage left of our proxies: stop at the last hop we can vouch for
        client = ip
        if not _trusted(ip, trusted):
            break
    return str(client)


def client_ip(conn: HTTPConnection) -> str | None:
    """Client address for security decisions (rate limits, webhook IP allow-lists, audit)."""
    peer = conn.client.host if conn.client else None
    return resolve_client_ip(
        peer, conn.headers.getlist("x-forwarded-for"), parse_networks(settings.trusted_proxies)
    )

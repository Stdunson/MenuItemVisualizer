# In-memory stand-in for Supabase, cleared on every restart
import time
import uuid
from collections import defaultdict, deque

from .models import Dish, ScanResponse

LIMITS = {"scan": (20, 3600), "image": (200, 3600)}  # (requests, seconds)

dishes: dict[str, Dish] = {}
scans: dict[tuple[str, str], ScanResponse] = {}
image_requests: set[str] = set()
hits: dict[tuple[str, str], deque] = defaultdict(deque)


def dish_id_for(key: str) -> str:
    return uuid.uuid5(uuid.NAMESPACE_URL, key).hex


def allow(device_id: str, action: str) -> bool:
    limit, window = LIMITS[action]
    queue, now = hits[(device_id, action)], time.monotonic()
    while queue and now - queue[0] > window:
        queue.popleft()
    if len(queue) >= limit:
        return False
    queue.append(now)
    return True

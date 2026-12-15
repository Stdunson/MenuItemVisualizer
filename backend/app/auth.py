import os
import secrets

from fastapi import Header, HTTPException


def authorize(x_dev_token: str | None = Header(default=None)) -> str:
    expected = os.getenv("DEV_AUTH_TOKEN")  # leave unset in production
    if expected and x_dev_token and secrets.compare_digest(x_dev_token.encode(), expected.encode()):
        return "dev-device"
    # App Attest verification is not written yet, so reject everything else
    raise HTTPException(401, "not authorized")

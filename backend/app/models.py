from dataclasses import dataclass
from typing import Literal

from pydantic import BaseModel, Field

# The 20 codes shared with the app; never rename one, only add
WARNING_CODES = (
    "milk", "egg", "peanut", "tree_nuts", "gluten", "soy", "fish",
    "crustaceans", "molluscs", "sesame", "mustard", "sulfites", "celery", "lupin",
    "pork", "beef", "meat", "alcohol", "gelatin", "honey",
)


class OCRLine(BaseModel):
    id: int
    text: str = Field(max_length=500)
    confidence: float = Field(ge=0, le=1)
    box: tuple[float, float, float, float]  # x, y, width, height


class LineCrop(BaseModel):
    line_id: int
    jpeg_base64: str = Field(max_length=700_000)  # about 500 KB of image


class ScanRequest(BaseModel):
    scan_id: str = Field(min_length=1, max_length=64)
    lines: list[OCRLine] = Field(min_length=1, max_length=300)
    crops: list[LineCrop] = Field(default=[], max_length=20)
    target_language: str = Field("en", pattern=r"^[a-z]{2,3}(-[A-Za-z]{2,8})?$")  # en, fr, zh-Hans


class Flag(BaseModel):
    code: str
    likelihood: Literal["listed", "common", "possible"]
    source: Literal["menu", "reviewed", "ai"]


class MenuItem(BaseModel):
    line_ids: list[int]
    original_name: str
    translated_name: str
    source_language: str
    price_text: str | None = None
    menu_flags: list[Flag] = []


class Dish(BaseModel):
    dish_id: str
    name: str
    description: str
    ingredients: list[str]
    flags: list[Flag]
    reviewed: bool = False
    image_url: str | None = None
    image_is_ai: bool = False
    image_credit: str | None = None  # author and license for Commons photos


class ScanItem(BaseModel):
    item: MenuItem
    dish: Dish | None
    status: Literal["ok", "info_unavailable"]


class ScanResponse(BaseModel):
    scan_id: str
    items: list[ScanItem]
    unread_line_ids: list[int]
    menu_title: str | None = None  # restaurant name from the menu header


class ImageResult(BaseModel):
    status: Literal["ready", "pending", "failed"]
    url: str | None = None
    is_ai: bool = False
    credit: str | None = None  # author and license for Commons photos


class Challenge(BaseModel):
    challenge: str


class Registration(BaseModel):
    key_id: str
    attestation: str  # base64
    challenge: str


class FeedbackRequest(BaseModel):
    report_id: str = Field(min_length=1, max_length=64)  # made by the phone, so retries are safe
    category: Literal["translation", "ai_image", "description", "allergen"]
    dish_id: str | None = Field(default=None, max_length=64)
    item_name: str | None = Field(default=None, max_length=200)  # for items with no dish
    language: str = Field(default="en", max_length=16)
    note: str | None = Field(default=None, max_length=500)


class FeedbackReceipt(BaseModel):
    id: str


@dataclass
class Entry:
    """A dish we have no text for yet and want the model to describe."""
    key: str  # normalized original name
    language: str  # language the name is written in
    item: MenuItem
    dish_id: str

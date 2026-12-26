# Picks the real Gemini code when GEMINI_API_KEY is set, otherwise the fake stand-in
from . import fake_gemini, gemini
from .gemini import AIError  # noqa: F401  (main.py catches it)
from .models import Dish, Entry, LineCrop, MenuItem, OCRLine


def mode() -> str:
    return "gemini" if gemini.enabled() else "fake"


def parse_menu(lines: list[OCRLine], crops: list[LineCrop],
               target_language: str) -> tuple[list[MenuItem], str | None, list[int]]:
    if gemini.enabled():
        return gemini.parse_menu(lines, crops, target_language)
    items, unread = fake_gemini.parse_menu(lines)
    return items, fake_gemini.menu_title(lines), unread


def describe_new_dishes(entries: list[Entry], target_language: str) -> dict[tuple[str, str], Dish | None]:
    if gemini.enabled():
        return gemini.describe_new_dishes(entries, target_language)
    return {(e.key, e.language): fake_gemini.enrich_dish(e.key, e.dish_id) for e in entries}

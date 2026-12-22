# Stand-in for Gemini so the app can be built before the real model is connected
import re
import unicodedata

from .models import Dish, Flag, MenuItem, OCRLine

PRICE = re.compile(r"[$€£]\s?\d+(?:[.,]\d{1,2})?|\d+[.,]\d{2}\s?[$€£]?")

SAMPLES = {
    "pad thai": ("Stir-fried rice noodles", ["rice noodles", "egg", "peanut", "fish sauce"],
                 ["peanut", "egg", "fish"]),
    "margherita pizza": ("Pizza with tomato and mozzarella", ["wheat flour", "tomato", "mozzarella"],
                         ["gluten", "milk"]),
    "tonkotsu ramen": ("Noodle soup with pork broth", ["wheat noodles", "pork broth", "egg"],
                       ["gluten", "pork", "meat", "egg"]),
}

MENU_WORDS = {"peanut": "peanut", "milk": "milk", "cheese": "milk", "egg": "egg",
              "pork": "pork", "beef": "beef", "shrimp": "crustaceans", "honey": "honey"}


def normalize_name(name: str) -> str:
    name = unicodedata.normalize("NFKC", PRICE.sub("", name)).casefold()
    return " ".join(re.sub(r"[^\w\s]", " ", name).split())


def menu_title(lines: list[OCRLine]) -> str | None:
    return "Sample Bistro"  # the real model reads the menu header


def parse_menu(lines: list[OCRLine]) -> tuple[list[MenuItem], list[int]]:
    items, unread = [], []
    for line in lines:
        price = PRICE.search(line.text)
        name = PRICE.sub("", line.text).strip(" .-\t")
        if not any(c.isalpha() for c in name):
            unread.append(line.id)
            continue
        words = normalize_name(name).split()
        codes = sorted({code for word, code in MENU_WORDS.items() if word in words or word + "s" in words})
        items.append(MenuItem(
            line_ids=[line.id], original_name=name, translated_name=name,
            source_language="en", price_text=price.group() if price else None,
            menu_flags=[Flag(code=c, likelihood="listed", source="menu") for c in codes],
        ))
    return items, unread


def enrich_dish(key: str, dish_id: str) -> Dish | None:
    if key not in SAMPLES:
        return None  # unknown dishes come back as info_unavailable
    description, ingredients, codes = SAMPLES[key]
    return Dish(
        dish_id=dish_id, name=key.title(), description=f"[sample] {description}",
        ingredients=ingredients,
        flags=[Flag(code=c, likelihood="common", source="ai") for c in codes],
    )

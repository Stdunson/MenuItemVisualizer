# Name cleanup shared by the fake and the real model code
import re
import unicodedata

PRICE = re.compile(r"[$€£]\s?\d+(?:[.,]\d{1,2})?|\d+[.,]\d{2}\s?[$€£]?")


def normalize_name(name: str) -> str:
    name = unicodedata.normalize("NFKC", PRICE.sub("", name)).casefold()
    return " ".join(re.sub(r"[^\w\s]", " ", name).split())

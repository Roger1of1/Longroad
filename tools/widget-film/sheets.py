"""Contact sheets of the film, to judge the feet and the neck picture by picture (a module; chapters.py calls it)."""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film  # noqa: E402

from PIL import Image, ImageDraw, ImageFont  # noqa: E402

FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"


def cells(stage: film.Stage, moments: list[tuple], box: tuple[float, float, float, float], ruler: int = 30) -> list[Image.Image]:
    """Each moment (label, place, speed, people[, whose strip]) cut to `box` (points from his place: left, up, right, down), with marks under it every
    `ruler` px of the strip that go back with the ground: the planted shoe keeps its distance from them."""
    font, found = ImageFont.truetype(FONT, 15), []
    k, foot = stage.k, stage.foot
    left, top, right, bottom = (round(v) for v in (foot[0] - box[0] * k, foot[1] - box[1] * k, foot[0] + box[2] * k, foot[1] + box[3] * k))
    for label, place, speed, people, *strip_of in moments:
        picture = stage.picture(place, speed, people, *strip_of).convert("RGB")
        cell = Image.new("RGB", (right - left, bottom - top + 34), (255, 255, 255))
        cell.paste(picture.crop((left, top, right, bottom)), (0, 0))
        pen = ImageDraw.Draw(cell)
        for n in range((place + int(left * 3 / k)) // ruler, (place + int(right * 3 / k)) // ruler + 2):
            x = (n * ruler - place) * k / 3 - left
            long = 14 if n % 4 == 0 else 7
            pen.line((x, bottom - top, x, bottom - top + long), fill=(200, 40, 40), width=3)
        pen.text((4, bottom - top + 15), label, font=font, fill=(0, 0, 0))
        found.append(cell)
    return found


def page(pictures: list[Image.Image], across: int, scale: float = 1, gap: int = 4) -> Image.Image:
    small = [one.resize((round(one.width * scale), round(one.height * scale)), Image.LANCZOS) if scale != 1 else one for one in pictures]
    wide, high = small[0].size
    sheet = Image.new("RGB", (across * (wide + gap) + gap, -(-len(small) // across) * (high + gap) + gap), (255, 255, 255))
    for n, one in enumerate(small):
        sheet.paste(one, (gap + n % across * (wide + gap), gap + n // across * (high + gap)))
    return sheet


def of_film(stage: film.Stage, made: film.score.Film, first: int, last: int, box=(40, 84, 44, 14), across: int = 12, scale: float = 0.5) -> Image.Image:
    """The tenths `first` to `last` of a film."""
    moments = [(f"{n}  {made.shots[n].name}  {made.speeds[n]}", made.places[n], made.speeds[n], [(made.age, made.shots[n], 0)]) for n in range(first, last)]
    return page(cells(stage, moments, box), across, scale)

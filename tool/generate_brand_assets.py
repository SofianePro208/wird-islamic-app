#!/usr/bin/env python3
"""Generates antialiased supersampled Android launcher icons, adaptive icons,
and light/dark splash screen emblems for Wird (وِرد)."""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"
FONT_BOLD = ROOT / "assets" / "fonts" / "IBMPlexSansArabic-Bold.ttf"
BRAND_OUT = ROOT / "assets" / "images" / "wird_icon_1024.png"

EMERALD_TOP = (15, 92, 77, 255)      # #0F5C4D
EMERALD_BOT = (7, 50, 42, 255)       # #07322A
EMERALD_INNER = (11, 74, 62, 255)    # #0B4A3E (opaque inner star fill)
NIGHT_INNER = (16, 48, 43, 255)      # #10302B
GOLD = (198, 161, 91, 255)           # #C6A15B
GOLD_LIGHT = (232, 204, 142, 255)    # #E8CC8E
IVORY = (250, 247, 242, 255)         # #FAF7F2


def vertical_gradient(size: int, top: tuple[int, ...], bot: tuple[int, ...]) -> Image.Image:
    img = Image.new("RGBA", (size, size))
    draw = ImageDraw.Draw(img)
    for y in range(size):
        t = y / max(1, size - 1)
        r = int(top[0] + (bot[0] - top[0]) * t)
        g = int(top[1] + (bot[1] - top[1]) * t)
        b = int(top[2] + (bot[2] - top[2]) * t)
        draw.line([(0, y), (size, y)], fill=(r, g, b, 255))
    return img


def star_square(cx: float, cy: float, r: float, rot: float) -> list[tuple[float, float]]:
    return [
        (cx + math.cos(rot + k * math.pi / 2) * r, cy + math.sin(rot + k * math.pi / 2) * r)
        for k in range(4)
    ]


def draw_emblem(
    canvas: Image.Image,
    *,
    cx: float,
    cy: float,
    radius: float,
    star_stroke: tuple[int, int, int, int],
    star_fill: tuple[int, int, int, int],
    text_color: tuple[int, int, int, int],
    crescent_color: tuple[int, int, int, int],
    stroke_w: int,
) -> None:
    draw = ImageDraw.Draw(canvas, "RGBA")

    # Outer concentric gold ring
    ring_r = radius * 0.96
    draw.ellipse(
        [cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r],
        outline=(star_stroke[0], star_stroke[1], star_stroke[2], 145),
        width=max(2, stroke_w // 2),
    )

    sq_r = radius * 0.84
    sq0 = star_square(cx, cy, sq_r, 0.0)
    sq1 = star_square(cx, cy, sq_r, math.pi / 4)

    # Fill both squares first with opaque inner fill so overlapping outlines stay clean.
    draw.polygon(sq0, fill=star_fill)
    draw.polygon(sq1, fill=star_fill)

    # Stroke both squares cleanly on top.
    draw.polygon(sq0, outline=star_stroke, width=stroke_w)
    draw.polygon(sq1, outline=star_stroke, width=stroke_w)

    # Clean crescent cutout using exact opaque inner fill color (zero halo seam).
    cr_r = radius * 0.145
    cr_y = cy - radius * 0.34
    draw.ellipse([cx - cr_r, cr_y - cr_r, cx + cr_r, cr_y + cr_r], fill=crescent_color)
    cut_dx = cr_r * 0.38
    cut_dy = -cr_r * 0.12
    cut_r = cr_r * 0.82
    draw.ellipse(
        [cx + cut_dx - cut_r, cr_y + cut_dy - cut_r, cx + cut_dx + cut_r, cr_y + cut_dy + cut_r],
        fill=star_fill,
    )

    # Crisp Arabic wordmark "وِرد" centered with HarfBuzz shaping.
    font_size = int(radius * 0.57)
    font = ImageFont.truetype(str(FONT_BOLD), font_size, layout_engine=ImageFont.Layout.RAQM)
    text = "وِرد"
    bbox = draw.textbbox((0, 0), text, font=font, direction="rtl", language="ar")
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = cx - tw / 2 - bbox[0]
    ty = cy + radius * 0.08 - th / 2 - bbox[1]
    draw.text((tx, ty), text, font=font, fill=text_color, direction="rtl", language="ar")


def build_master_icon(size: int = 1024) -> Image.Image:
    ss = size * 2  # 2x supersampling for silky antialiased edges
    bg = vertical_gradient(ss, EMERALD_TOP, EMERALD_BOT)
    draw_emblem(
        bg,
        cx=ss / 2,
        cy=ss / 2,
        radius=ss * 0.42,
        star_stroke=GOLD_LIGHT,
        star_fill=EMERALD_INNER,
        text_color=IVORY,
        crescent_color=GOLD_LIGHT,
        stroke_w=30,
    )
    return bg.resize((size, size), Image.Resampling.LANCZOS)


def build_adaptive_foreground(size: int = 432) -> Image.Image:
    ss = size * 2
    canvas = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    draw_emblem(
        canvas,
        cx=ss / 2,
        cy=ss / 2,
        radius=ss * 0.29,
        star_stroke=GOLD_LIGHT,
        star_fill=EMERALD_INNER,
        text_color=IVORY,
        crescent_color=GOLD_LIGHT,
        stroke_w=max(8, ss // 64),
    )
    return canvas.resize((size, size), Image.Resampling.LANCZOS)


def build_round_icon(master: Image.Image, size: int) -> Image.Image:
    ss = size * 2
    scaled = master.resize((ss, ss), Image.Resampling.LANCZOS)
    mask = Image.new("L", (ss, ss), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, ss - 1, ss - 1], fill=255)
    out = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    out.paste(scaled, (0, 0), mask)
    return out.resize((size, size), Image.Resampling.LANCZOS)


def build_splash_emblem(size: int, *, dark: bool) -> Image.Image:
    ss = size * 2
    canvas = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    bg_inner = NIGHT_INNER if dark else EMERALD_TOP
    stroke = GOLD_LIGHT if dark else GOLD
    draw = ImageDraw.Draw(canvas, "RGBA")
    disc_r = ss * 0.45
    cx = cy = ss / 2
    draw.ellipse([cx - disc_r, cy - disc_r, cx + disc_r, cy + disc_r], fill=bg_inner)
    draw_emblem(
        canvas,
        cx=cx,
        cy=cy,
        radius=ss * 0.37,
        star_stroke=stroke,
        star_fill=bg_inner,
        text_color=IVORY,
        crescent_color=GOLD_LIGHT,
        stroke_w=max(8, ss // 56),
    )
    return canvas.resize((size, size), Image.Resampling.LANCZOS)


def write_xml(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")


def main() -> None:
    BRAND_OUT.parent.mkdir(parents=True, exist_ok=True)
    master = build_master_icon(1024)
    master.save(BRAND_OUT)

    densities = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for name, px in densities.items():
        d = RES / f"mipmap-{name}"
        d.mkdir(parents=True, exist_ok=True)
        master.resize((px, px), Image.Resampling.LANCZOS).save(d / "ic_launcher.png")
        build_round_icon(master, px).save(d / "ic_launcher_round.png")

    fg_densities = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    for name, px in fg_densities.items():
        d = RES / f"drawable-{name}"
        d.mkdir(parents=True, exist_ok=True)
        build_adaptive_foreground(px).save(d / "ic_launcher_foreground.png")

    nodpi = RES / "drawable-nodpi"
    nodpi.mkdir(parents=True, exist_ok=True)
    build_splash_emblem(320, dark=False).save(nodpi / "splash_emblem_light.png")
    build_splash_emblem(320, dark=True).save(nodpi / "splash_emblem_dark.png")

    adaptive_xml = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>"""
    write_xml(RES / "mipmap-anydpi-v26" / "ic_launcher.xml", adaptive_xml)
    write_xml(RES / "mipmap-anydpi-v26" / "ic_launcher_round.xml", adaptive_xml)

    write_xml(
        RES / "values" / "colors.xml",
        """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#0F5C4D</color>
    <color name="splash_background_light">#FAF7F2</color>
    <color name="splash_background_dark">#0D1514</color>
</resources>""",
    )

    light_splash = """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background_light" />
    <item
        android:width="148dp"
        android:height="148dp"
        android:gravity="center">
        <bitmap
            android:gravity="fill"
            android:src="@drawable/splash_emblem_light" />
    </item>
</layer-list>"""
    write_xml(RES / "drawable" / "launch_background.xml", light_splash)
    write_xml(RES / "drawable-v21" / "launch_background.xml", light_splash)

    dark_splash = """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background_dark" />
    <item
        android:width="148dp"
        android:height="148dp"
        android:gravity="center">
        <bitmap
            android:gravity="fill"
            android:src="@drawable/splash_emblem_dark" />
    </item>
</layer-list>"""
    write_xml(RES / "drawable-night" / "launch_background.xml", dark_splash)
    write_xml(RES / "drawable-night-v21" / "launch_background.xml", dark_splash)

    write_xml(
        RES / "values-v31" / "styles.xml",
        """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowSplashScreenBackground">@color/splash_background_light</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_emblem_light</item>
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">?android:colorBackground</item>
    </style>
</resources>""",
    )
    write_xml(
        RES / "values-night-v31" / "styles.xml",
        """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowSplashScreenBackground">@color/splash_background_dark</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_emblem_dark</item>
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowBackground">?android:colorBackground</item>
    </style>
</resources>""",
    )

    print(f"Regenerated supersampled assets: {BRAND_OUT} ({BRAND_OUT.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()

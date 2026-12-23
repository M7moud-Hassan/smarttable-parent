# -*- coding: utf-8 -*-
"""يولّد أيقونات المناسبات والتنبيه لأندرويد و iOS من الأيقونة الأصلية.

الصور الناتجة **مؤقّتة للتجربة فقط** (شريط ملوّن + رمز هندسي بسيط فوق
الأيقونة الأصلية)، والغرض منها أن تُختبر آلية التبديل كاملةً قبل أن يسلّم
المصمّم الأيقونات الحقيقية. عند وصول التصاميم: ضع لكل مناسبة ملف 1024x1024
في assets/occasion_icons/<key>.png ثم أعد تشغيل هذا السكربت بالعلم --from-art،
فيُنتج المقاسات كلها في أماكنها بلا لمس أي كود.

    python tool/gen_occasion_icons.py            # توليد المؤقّتة
    python tool/gen_occasion_icons.py --from-art # من تصاميم المصمّم
"""
import json
import os
import sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE_ICON = os.path.join(ROOT, "assets", "icons", "logo.png")
ART_DIR = os.path.join(ROOT, "assets", "occasion_icons")

ANDROID_RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
IOS_ASSETS = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets")

# المفتاح -> (اسم مورد أندرويد، اسم appiconset في iOS، لون الشريط، الرمز)
OCCASIONS = [
    ("hijri_new_year", "launcher_icon_hijri_new_year", "AppIconHijriNewYear",
     (26, 115, 92), "crescent"),
    ("ramadan", "launcher_icon_ramadan", "AppIconRamadan",
     (74, 46, 130), "lantern"),
    ("eid", "launcher_icon_eid", "AppIconEid",
     (198, 134, 28), "star"),
    ("school_start", "launcher_icon_school_start", "AppIconSchoolStart",
     (28, 86, 150), "cap"),
    ("national_day", "launcher_icon_national_day", "AppIconNationalDay",
     (17, 110, 60), "flag"),
]

# أيقونات التنبيه — لا موعد لها، يأمر بها الخادم (AppIconNudgePolicy).
#
# ولا appiconset لها: التبديل الصامت والتطبيق مغلق لا سبيل إليه على iOS
# (setAlternateIconName لا ينجح إلا والتطبيق في المقدّمة)، فأيقونةٌ تُبنى له
# وزنٌ في الحزمة بلا شيء يستعملها. ومن هنا `None` في موضع اسم المجموعة.
NUDGES = [
    ("behavior_alert", "launcher_icon_behavior_alert", None,
     (176, 42, 42), "alert"),
    ("inactivity", "launcher_icon_inactivity", None,
     (62, 72, 92), "bell"),
]

ANDROID_DENSITIES = {
    "mipmap-mdpi": 48, "mipmap-hdpi": 72, "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144, "mipmap-xxxhdpi": 192,
}

# نفس بنية AppIcon.appiconset الحالية، بلا مُدخل ios-marketing: الأيقونة
# البديلة لا تظهر في المتجر، ووجود 1024 ثانية يرفضه تحقّق الرفع أحيانًا.
IOS_IMAGES = [
    ("20x20", "iphone", "2x"), ("20x20", "iphone", "3x"),
    ("29x29", "iphone", "1x"), ("29x29", "iphone", "2x"), ("29x29", "iphone", "3x"),
    ("40x40", "iphone", "2x"), ("40x40", "iphone", "3x"),
    ("57x57", "iphone", "1x"), ("57x57", "iphone", "2x"),
    ("60x60", "iphone", "2x"), ("60x60", "iphone", "3x"),
    ("20x20", "ipad", "1x"), ("20x20", "ipad", "2x"),
    ("29x29", "ipad", "1x"), ("29x29", "ipad", "2x"),
    ("40x40", "ipad", "1x"), ("40x40", "ipad", "2x"),
    ("50x50", "ipad", "1x"), ("50x50", "ipad", "2x"),
    ("72x72", "ipad", "1x"), ("72x72", "ipad", "2x"),
    ("76x76", "ipad", "1x"), ("76x76", "ipad", "2x"),
    ("83.5x83.5", "ipad", "2x"),
]


def _glyph(draw, kind, box, color):
    """رمز أبيض بسيط داخل المربع box=(x0,y0,x1,y1)."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    cx, cy = x0 + w / 2, y0 + h / 2
    white = (255, 255, 255, 255)

    if kind == "crescent":
        r = h * 0.46
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=white)
        draw.ellipse([cx - r * 0.55, cy - r * 0.9, cx + r * 1.35, cy + r * 0.9],
                     fill=color)
    elif kind == "lantern":
        draw.rectangle([cx - w * 0.16, cy - h * 0.34, cx + w * 0.16, cy + h * 0.30],
                       fill=white)
        draw.rectangle([cx - w * 0.26, cy - h * 0.44, cx + w * 0.26, cy - h * 0.34],
                       fill=white)
        draw.rectangle([cx - w * 0.26, cy + h * 0.30, cx + w * 0.26, cy + h * 0.40],
                       fill=white)
    elif kind == "star":
        r, ri = h * 0.48, h * 0.20
        pts = []
        import math
        for i in range(10):
            ang = -math.pi / 2 + i * math.pi / 5
            rad = r if i % 2 == 0 else ri
            pts.append((cx + rad * math.cos(ang), cy + rad * math.sin(ang)))
        draw.polygon(pts, fill=white)
    elif kind == "alert":
        # علامة تعجّب: ساقٌ ونقطة. أقرب ما يُقرأ تحذيرًا بحجم 48 بكسل.
        draw.rectangle([cx - w * 0.07, cy - h * 0.44, cx + w * 0.07, cy + h * 0.14],
                       fill=white)
        draw.ellipse([cx - w * 0.09, cy + h * 0.26, cx + w * 0.09, cy + h * 0.44],
                     fill=white)
    elif kind == "bell":
        # جرس: قبّةٌ وقاعدةٌ ولسان. «عُدْ إلى التطبيق» بلا حرفٍ يُقرأ.
        draw.pieslice([cx - w * 0.30, cy - h * 0.44, cx + w * 0.30, cy + h * 0.32],
                      180, 360, fill=white)
        draw.rectangle([cx - w * 0.30, cy - h * 0.06, cx + w * 0.30, cy + h * 0.20],
                       fill=white)
        draw.rectangle([cx - w * 0.38, cy + h * 0.20, cx + w * 0.38, cy + h * 0.30],
                       fill=white)
        draw.ellipse([cx - w * 0.09, cy + h * 0.32, cx + w * 0.09, cy + h * 0.48],
                     fill=white)
    elif kind == "cap":
        draw.polygon([(cx, cy - h * 0.34), (cx + w * 0.44, cy - h * 0.06),
                      (cx, cy + h * 0.22), (cx - w * 0.44, cy - h * 0.06)],
                     fill=white)
        draw.rectangle([cx - w * 0.16, cy + h * 0.04, cx + w * 0.16, cy + h * 0.34],
                       fill=white)
    elif kind == "flag":
        draw.rectangle([cx - w * 0.06, cy - h * 0.44, cx - w * 0.01, cy + h * 0.44],
                       fill=white)
        draw.polygon([(cx - w * 0.01, cy - h * 0.40), (cx + w * 0.42, cy - h * 0.24),
                      (cx - w * 0.01, cy - h * 0.06)], fill=white)


def build_master(color, glyph):
    """أيقونة 1024 مؤقّتة: الأصلية + شريط سفلي ملوّن + رمز."""
    base = Image.open(BASE_ICON).convert("RGBA")
    if base.size != (1024, 1024):
        base = base.resize((1024, 1024), Image.LANCZOS)
    out = base.copy()
    draw = ImageDraw.Draw(out)
    bar_top = int(1024 * 0.74)
    fill = color + (255,)
    draw.rectangle([0, bar_top, 1024, 1024], fill=fill)
    pad = int(1024 * 0.035)
    _glyph(draw, glyph, (pad, bar_top + pad, 1024 - pad, 1024 - pad), fill)
    return out


def load_master(key, color, glyph, from_art):
    if from_art:
        path = os.path.join(ART_DIR, key + ".png")
        if not os.path.isfile(path):
            raise SystemExit("ناقص تصميم: " + path)
        return Image.open(path).convert("RGBA").resize((1024, 1024), Image.LANCZOS)
    return build_master(color, glyph)


def write_android(master, res_name):
    for folder, size in ANDROID_DENSITIES.items():
        target = os.path.join(ANDROID_RES, folder)
        os.makedirs(target, exist_ok=True)
        master.resize((size, size), Image.LANCZOS).save(
            os.path.join(target, res_name + ".png"))


def write_ios(master, set_name):
    # iOS يرفض قناة الشفافية في أيقونة التطبيق، فتُسطَّح على أبيض.
    flat = Image.new("RGB", master.size, (255, 255, 255))
    flat.paste(master, mask=master.split()[3] if master.mode == "RGBA" else None)
    target = os.path.join(IOS_ASSETS, set_name + ".appiconset")
    os.makedirs(target, exist_ok=True)
    images = []
    for size, idiom, scale in IOS_IMAGES:
        base_pt = float(size.split("x")[0])
        px = int(round(base_pt * int(scale[0])))
        fname = "%s-%s@%s.png" % (set_name, size, scale)
        flat.resize((px, px), Image.LANCZOS).save(os.path.join(target, fname))
        images.append({"size": size, "idiom": idiom,
                       "filename": fname, "scale": scale})
    with open(os.path.join(target, "Contents.json"), "w", encoding="utf-8") as fh:
        json.dump({"images": images, "info": {"version": 1, "author": "xcode"}},
                  fh, indent=2)


def main():
    from_art = "--from-art" in sys.argv
    for key, res_name, set_name, color, glyph in OCCASIONS + NUDGES:
        master = load_master(key, color, glyph, from_art)
        write_android(master, res_name)
        if set_name:
            write_ios(master, set_name)
        print("تم: %-16s -> %s.png / %s" % (
            key, res_name,
            set_name + ".appiconset" if set_name else "أندرويد فقط",
        ))
    print("\nالمصدر: %s" % ("assets/occasion_icons/" if from_art else "مؤقّت من logo.png"))


if __name__ == "__main__":
    main()

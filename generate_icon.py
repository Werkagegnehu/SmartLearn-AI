import os
import math
from PIL import Image, ImageDraw, ImageFilter

def generate_smartlearn_master_icon():
    # Render at 2048x2048 for pristine supersampled anti-aliasing
    S = 2048
    scale = S / 1024.0

    # 1. Base Gradient Canvas
    grad_base = Image.new("RGBA", (256, 256))
    c_top_left = (10, 18, 48)     # Deep Midnight Navy
    c_center = (24, 76, 205)      # Electric Royal Blue
    c_bot_right = (100, 36, 210)  # Rich Indigo / Purple

    for y in range(256):
        ty = y / 255.0
        for x in range(256):
            tx = x / 255.0
            diag = (tx * 0.45 + ty * 0.55)
            if diag < 0.5:
                u = diag / 0.5
                r = int(c_top_left[0] * (1 - u) + c_center[0] * u)
                g = int(c_top_left[1] * (1 - u) + c_center[1] * u)
                b = int(c_top_left[2] * (1 - u) + c_center[2] * u)
            else:
                u = (diag - 0.5) / 0.5
                r = int(c_center[0] * (1 - u) + c_bot_right[0] * u)
                g = int(c_center[1] * (1 - u) + c_bot_right[1] * u)
                b = int(c_center[2] * (1 - u) + c_bot_right[2] * u)
            grad_base.putpixel((x, y), (r, g, b, 255))

    canvas = grad_base.resize((S, S), Image.Resampling.BICUBIC)

    # 2. Ambient Light Flare (Cyan Glow behind emblem)
    glow_map = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow_map)
    for r in range(120, 0, -2):
        alpha = int(75 * (1.0 - (r / 120.0) ** 1.5))
        glow_draw.ellipse(
            [(128 - r, 115 - r), (128 + r, 115 + r)],
            fill=(56, 189, 248, alpha)
        )
    glow_hires = glow_map.resize((S, S), Image.Resampling.BICUBIC)
    canvas = Image.alpha_composite(canvas, glow_hires)

    # Drawing layer on top
    draw = ImageDraw.Draw(canvas)

    def P(x, y):
        return (x * scale, y * scale)

    # 3. Soft Drop Shadows for Emblem Elements
    shadow_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    s_draw = ImageDraw.Draw(shadow_layer)

    book_shadow_pts = [
        P(512, 545), P(250, 520), P(238, 705), P(512, 775),
        P(786, 705), P(774, 520)
    ]
    s_draw.polygon(book_shadow_pts, fill=(0, 5, 25, 140))
    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(int(24 * scale)))
    canvas = Image.alpha_composite(canvas, shadow_layer)
    draw = ImageDraw.Draw(canvas)

    # 4. Open Knowledge Book (Layered 3D Pages)
    left_back = [P(512, 530), P(258, 496), P(248, 685), P(512, 755)]
    draw.polygon(left_back, fill=(200, 220, 248))

    right_back = [P(512, 530), P(766, 496), P(776, 685), P(512, 755)]
    draw.polygon(right_back, fill=(185, 210, 242))

    # Inner Pages (Clean Brilliant White to Ice-Blue)
    left_page = [P(508, 520), P(266, 485), P(258, 670), P(508, 740)]
    draw.polygon(left_page, fill=(255, 255, 255))

    right_page = [P(516, 520), P(758, 485), P(766, 670), P(516, 740)]
    draw.polygon(right_page, fill=(244, 248, 255))

    # Subtle Page Lines
    line_col = (180, 205, 235)
    for i in range(4):
        ly = 550 + i * 36
        draw.line([P(310, ly - 10), P(460, ly)], fill=line_col, width=int(5 * scale))
        draw.line([P(564, ly), P(714, ly - 10)], fill=line_col, width=int(5 * scale))

    # Spine Center Fold
    draw.line([P(512, 515), P(512, 745)], fill=(140, 175, 220), width=int(6 * scale))

    # 5. Graduation Cap (Mortarboard)
    cap_base = [P(400, 395), P(624, 395), P(600, 440), P(424, 440)]
    draw.polygon(cap_base, fill=(15, 35, 95))

    cap_top = [P(512, 255), P(785, 345), P(512, 435), P(239, 345)]
    draw.polygon(cap_top, fill=(28, 62, 160))

    cap_top_right = [P(512, 255), P(785, 345), P(512, 435)]
    draw.polygon(cap_top_right, fill=(38, 80, 195))

    btn_r = 16 * scale
    draw.ellipse(
        [(512 * scale - btn_r, 345 * scale - btn_r),
         (512 * scale + btn_r, 345 * scale + btn_r)],
        fill=(251, 191, 36)
    )

    # 6. Golden Tassel
    tassel_col = (251, 191, 36)
    tassel_shade = (217, 119, 6)
    tassel_pts = [P(512, 345), P(430, 360), P(350, 395), P(315, 450)]
    for i in range(len(tassel_pts) - 1):
        draw.line([tassel_pts[i], tassel_pts[i+1]], fill=tassel_col, width=int(6 * scale))

    draw.ellipse(
        [(315 * scale - 10 * scale, 450 * scale - 8 * scale),
         (315 * scale + 10 * scale, 450 * scale + 8 * scale)],
        fill=tassel_shade
    )
    draw.polygon([P(305, 452), P(325, 452), P(332, 500), P(298, 500)], fill=tassel_col)

    # 7. AI Brain Neural Constellation & Sparks
    nodes = [
        (P(512, 480), (56, 189, 248), 12),
        (P(440, 465), (251, 191, 36), 9),
        (P(584, 465), (251, 191, 36), 9),
        (P(380, 505), (56, 189, 248), 7),
        (P(644, 505), (56, 189, 248), 7),
    ]

    circuit_col = (96, 165, 250, 200)
    draw.line([P(440, 465), P(512, 480)], fill=circuit_col, width=int(3 * scale))
    draw.line([P(584, 465), P(512, 480)], fill=circuit_col, width=int(3 * scale))
    draw.line([P(440, 465), P(380, 505)], fill=circuit_col, width=int(3 * scale))
    draw.line([P(584, 465), P(644, 505)], fill=circuit_col, width=int(3 * scale))

    for pt, col, sz in nodes:
        r = sz * scale
        draw.ellipse([(pt[0] - r, pt[1] - r), (pt[0] + r, pt[1] + r)], fill=col)

    # 8. AI Stars
    def draw_star(cx, cy, outer_r, inner_r, fill_col):
        star_pts = []
        for i in range(8):
            ang = i * (math.pi / 4)
            r = outer_r if (i % 2 == 0) else inner_r
            star_pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
        draw.polygon(star_pts, fill=fill_col)

    draw_star(755 * scale, 245 * scale, 42 * scale, 12 * scale, (253, 224, 71))
    draw_star(755 * scale, 245 * scale, 24 * scale, 7 * scale, (255, 255, 255))
    draw_star(280 * scale, 280 * scale, 22 * scale, 6 * scale, (147, 197, 253))

    # 9. SmartLearn Emblem "S"
    draw.arc(
        [(486 * scale, 600 * scale), (538 * scale, 642 * scale)],
        start=110, end=350, fill=(37, 99, 235), width=int(10 * scale)
    )
    draw.arc(
        [(486 * scale, 634 * scale), (538 * scale, 678 * scale)],
        start=-70, end=170, fill=(124, 58, 237), width=int(10 * scale)
    )
    draw.line([P(526, 624), P(498, 654)], fill=(79, 70, 229), width=int(10 * scale))

    # 10. Inner Rim Sheen
    rim_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    rim_draw = ImageDraw.Draw(rim_layer)
    rim_draw.rounded_rectangle(
        [(16 * scale, 16 * scale), (S - 16 * scale, S - 16 * scale)],
        radius=int(220 * scale),
        outline=(255, 255, 255, 45),
        width=int(4 * scale)
    )
    canvas = Image.alpha_composite(canvas, rim_layer)

    # 11. Downsample to 1024x1024
    master_1024 = canvas.resize((1024, 1024), Image.Resampling.LANCZOS)
    return master_1024


def save_all_app_icons(master_1024):
    # 1. assets/icons/app_icon.png
    os.makedirs("assets/icons", exist_ok=True)
    master_1024.convert("RGBA").save("assets/icons/app_icon.png", format="PNG", optimize=True)
    print("Saved: assets/icons/app_icon.png (1024x1024)")

    # 2. Android Mipmaps
    android_targets = {
        "android/app/src/main/res/mipmap-mdpi/ic_launcher.png": (48, 48),
        "android/app/src/main/res/mipmap-hdpi/ic_launcher.png": (72, 72),
        "android/app/src/main/res/mipmap-xhdpi/ic_launcher.png": (96, 96),
        "android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png": (144, 144),
        "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png": (192, 192),
    }

    for path, size in android_targets.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        resized = master_1024.resize(size, Image.Resampling.LANCZOS)
        resized.save(path, format="PNG", optimize=True)
        print(f"Saved Android icon: {path} {size}")

    # 3. iOS Icons
    ios_base = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    ios_targets = {
        "Icon-App-1024x1024@1x.png": (1024, 1024),
        "Icon-App-20x20@1x.png": (20, 20),
        "Icon-App-20x20@2x.png": (40, 40),
        "Icon-App-20x20@3x.png": (60, 60),
        "Icon-App-29x29@1x.png": (29, 29),
        "Icon-App-29x29@2x.png": (58, 58),
        "Icon-App-29x29@3x.png": (87, 87),
        "Icon-App-40x40@1x.png": (40, 40),
        "Icon-App-40x40@2x.png": (80, 80),
        "Icon-App-40x40@3x.png": (120, 120),
        "Icon-App-60x60@2x.png": (120, 120),
        "Icon-App-60x60@3x.png": (180, 180),
        "Icon-App-76x76@1x.png": (76, 76),
        "Icon-App-76x76@2x.png": (152, 152),
        "Icon-App-83.5x83.5@2x.png": (167, 167),
    }

    if os.path.exists(ios_base):
        for name, size in ios_targets.items():
            p = os.path.join(ios_base, name)
            resized = master_1024.resize(size, Image.Resampling.LANCZOS)
            resized.save(p, format="PNG", optimize=True)
            print(f"Saved iOS icon: {name} {size}")

    # 4. Web Icons
    web_targets = {
        "web/icons/Icon-192.png": (192, 192),
        "web/icons/Icon-512.png": (512, 512),
        "web/icons/Icon-maskable-192.png": (192, 192),
        "web/icons/Icon-maskable-512.png": (512, 512),
        "web/favicon.png": (32, 32),
    }

    for path, size in web_targets.items():
        if os.path.exists(os.path.dirname(path)):
            resized = master_1024.resize(size, Image.Resampling.LANCZOS)
            resized.save(path, format="PNG", optimize=True)
            print(f"Saved Web icon: {path} {size}")

    # 5. Windows .ico
    win_ico = "windows/runner/resources/app_icon.ico"
    if os.path.exists(os.path.dirname(win_ico)):
        ico_sizes = [(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
        master_1024.save(win_ico, format="ICO", sizes=ico_sizes)
        print("Saved Windows icon: app_icon.ico")


if __name__ == "__main__":
    print("Generating SmartLearn AI master icon and all device mipmaps...")
    icon = generate_smartlearn_master_icon()
    save_all_app_icons(icon)
    print("ALL app icons successfully generated!")

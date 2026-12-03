"""Compare real Chromium demo layers against the Godot capture scene.

Start the unchanged local demo server, then run the capture and comparison
commands in docs/arena-environment.md. This tool only writes under --output.
"""
import argparse
import base64
import csv
from pathlib import Path

import numpy as np
from PIL import Image
from playwright.sync_api import sync_playwright


def compare(expected, actual, output, stem):
    with Image.open(expected) as ref, Image.open(actual) as game:
        ref, game = ref.convert("RGB"), game.convert("RGB")
        if ref.size != game.size:
            raise ValueError(f"{stem}: different image sizes {ref.size}, {game.size}")
        diff = np.abs(np.asarray(ref, dtype=int) - np.asarray(game, dtype=int))
        Image.blend(ref, game, .5).save(output / (stem + "-overlay.png"))
        Image.fromarray(np.uint8((diff * 8).clip(0,255))).save(output / (stem + "-difference-x8.png"))
        peak = diff.max(axis=2)
        return [stem, (peak == 0).mean(), (peak > 3).mean(), diff.mean(), diff.max()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--demo-url", required=True)
    parser.add_argument("--captures", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--browser", help="Optional Chromium executable")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as pw, (args.output / "metrics.csv").open("w", newline="") as report:
        browser = pw.chromium.launch(executable_path=args.browser)
        page = browser.new_page(viewport={"width":1024,"height":576},device_scale_factor=1)
        page.goto(args.demo_url)
        page.wait_for_function("window.castleProgressionTest?.ready()")
        page.add_style_tag(content="#wrap > :not(#stage) { visibility:hidden!important }")
        rows = csv.writer(report)
        rows.writerow(["capture","exact_rgb_fraction","fraction_max_channel_over_3","mean_abs_channel","max_abs_channel"])
        for season in ["spring","summer","autumn","winter"]:
            page.evaluate("""s => {
                const select = document.getElementById('floorStyle');
                select.value = s; select.dispatchEvent(new Event('change')); paused = true;
            }""", season)
            for roof_id in [5,2,8,3,6]:
                page.evaluate("v => {roof.value = String(v); roof.dispatchEvent(new Event('change'))}", roof_id)
                for stones in ([True, False] if roof_id == 5 else [True]):
                    png = page.evaluate("""on => {
                        document.getElementById('sceneryStyle').value = on ? 'on' : 'off';
                        rebuildGround();
                        ctx.clearRect(0,0,W,H); ctx.drawImage(bg,0,0);
                        const sc = castMask.getContext('2d');
                        sc.clearRect(0,0,W,H); sc.drawImage(staticCast,0,0);
                        compositeMask(sc,castMask,LIGHT.castAlpha);
                        ctx.drawImage(castle,0,0); return c.toDataURL();
                    }""", stones)
                    name = f"{season}-{roof_id}" + ("" if stones else "-off")
                    native = args.output / (name+".png")
                    native.write_bytes(base64.b64decode(png.split(",")[1]))
                    view = args.output / (name+"-view.png")
                    page.screenshot(path=view)
                    for path in (native, view):
                        rows.writerow(compare(path, args.captures / path.name, args.output, path.stem))
        browser.close()


if __name__ == "__main__":
    main()

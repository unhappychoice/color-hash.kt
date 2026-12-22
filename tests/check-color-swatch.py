import sys
from xml.etree import ElementTree

path, expected_hex = sys.argv[1:]
svg = ElementTree.parse(path).getroot()
namespace = "{http://www.w3.org/2000/svg}"

samples = [element for element in svg.iter() if element.get("id") == "sample"]
if len(samples) != 1 or samples[0].tag != namespace + "rect":
    raise SystemExit(f'{path}: expected exactly one element with id="sample", an SVG rectangle')
if samples[0].get("fill") != expected_hex:
    raise SystemExit(f"{path}: expected sample fill {expected_hex}")

title = svg.findtext(f"{namespace}title[@id='title']")
if title != f"ColorHash output for “hex color”: {expected_hex}":
    raise SystemExit(f"{path}: expected a title describing the color {expected_hex}")
if not any(text.text == expected_hex for text in svg.iter(namespace + "text")):
    raise SystemExit(f"{path}: expected a text label with {expected_hex}")

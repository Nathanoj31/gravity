"""Entfernt den Alphakanal vom Standard-Icon (iOS verlangt ein deckendes Icon)."""
from pathlib import Path
from PIL import Image

icon = Path(__file__).resolve().parents[2] / "App/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
Image.open(icon).convert("RGB").save(icon, optimize=True)
print("deckend:", icon.name)

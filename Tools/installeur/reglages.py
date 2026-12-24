# La fenêtre de l'installeur, lue par dmgbuild (voir faire.sh).
app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
# Pas de « hide_extensions » : cette marque posée sur l'app abîme sa signature, et macOS la dirait endommagée.
icon = app + "/Contents/Resources/AppIcon.icns"
background = defines["fond"]
format = "ULFO"
window_rect = ((240, 180), (660, 448))
icon_size = 124
text_size = 13
icon_locations = {"Aero Notch.app": (180, 190), "Applications": (480, 190)}

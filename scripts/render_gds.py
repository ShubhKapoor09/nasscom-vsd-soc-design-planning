# Render a GDS to PNG with KLayout in batch mode.
# klayout -zz -r render_gds.py -rd gds=<in.gds> -rd lyp=<layers.lyp> -rd out=<out.png>
#         [-rd win="x1 y1 x2 y2"] [-rd w=1600] [-rd h=1600]
import pya

w = int(globals().get("w", 1600))
h = int(globals().get("h", 1600))
lv = pya.LayoutView()
lv.set_config("background-color", "#ffffff")
lv.set_config("grid-visible", "false")
lv.set_config("text-visible", "false")
lv.load_layout(gds, True)
lv.load_layer_props(lyp)
lv.max_hier()
win = globals().get("win", "")
if win:
    x1, y1, x2, y2 = map(float, win.split())
    lv.zoom_box(pya.DBox(x1, y1, x2, y2))
else:
    lv.zoom_fit()
lv.save_image(out, w, h)
print("wrote", out)

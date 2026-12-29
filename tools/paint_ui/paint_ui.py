"""Paints the game's UI art in the globe menu's style into game/assets/sprites (static PNGs).
    python tools/paint_ui/paint_ui.py        (Pillow only, about 20 s; then godot --headless --path . --import)
icons.py = single objects, scenes.py = level pictures, story cards, emblems, brush.py = the brush.
Do not hand-edit the PNGs: change the script and run it again. New level: add its picture to
scenes.tiles() under its catalog id and set it as the entry's thumbnail in level_catalog.tres."""
import os
import sys
import brush, icons as I, scenes as S, extras as E, street as T, wardrobe as R, attic as A

OUT = os.path.join(brush.ROOT, "game", "assets", "sprites")

def save(im, path):
    f = os.path.join(OUT, path + ".png"); os.makedirs(os.path.dirname(f), exist_ok=True); im.save(f, optimize=True)

U = "single/ui/"
ONLY_EXTRAS = "--extras" in sys.argv   # skip the slow pictures
save(E.logo(), U + "logo"); save(E.poster(), U + "story/wanted_poster"); save(E.frame(960, 492), U + "map/picture_frame"); save(E.gear(), U + "gear"); save(E.play_button(), U + "globe_art/play")
save(E.boot_splash(E.logo()), U + "boot_splash")
for k, im in enumerate(E.menu_bats()): save(im, U + "globe/bat_%d" % k)
for k, im in enumerate(E.menu_crows()): save(im, U + "globe/crow_%d" % k)
save(E.crow_sitting(), U + "globe/crow_sitting"); save(I.crypt_lock(True), U + "story/lock_open"); save(E.stick_glow(), U + "move/sun_glow"); save(E.scaled(I.moon(True), .7), U + "score/slider_moon"); save(E.dizzy_star(), U + "story/dizzy_star"); save(E.blood_drop(), U + "story/blood_drop"); save(E.hide_eyes(), U + "story/hide_eyes")
for im, n in zip(E.gates(), ("out", "locked", "chain")): save(im, U + "globe_art/gate_" + n)
for n, im in I.goal_signs().items(): save(im, U + "score/goal_" + n)
for n, im in R.hangers().items(): save(im, U + "capes/" + n)
save(R.wardrobe_button(), U + "capes/wardrobe"); save(R.new_mark(), U + "capes/new")
for n, im in {"notice": A.notice(), "floor": A.floor(), "crate": A.crate(), "sunbeam": A.sunbeam(), "shutter": A.shutter(), "web": A.web(), "cord": A.cord()}.items(): save(im, U + "daily/" + n)
save(E.fly_button(), U + "move/fly_button"); save(E.flight_bats(), "single/vfx/flight_bats"); save(T.signs(), "single/vfx/street_signs"); save(T.owl(), "single/vfx/owl"); save(T.cat(), "single/vfx/cat")
if ONLY_EXTRAS: sys.exit()
for path, im in {
    U + "story/key": I.sun_key(), U + "story/lock": I.crypt_lock(), U + "story/bite_fangs": I.fangs(), U + "story/order_seal": I.order_seal(),
    U + "story/lost_bat": I.lost_bat(), U + "move/hide_button": I.hide_button(), U + "move/leave_button": I.hide_button(True),
    U + "move/move_knob": I.move_knob(), U + "move/move_ring": I.move_ring(), U + "move/sun_knob": I.sun_knob(), U + "move/sun_ring": I.sun_ring(),
    U + "score/icon_sun_turn": I.sun_turn(), U + "score/moon_lit": I.moon(True), U + "score/moon_dim": I.moon(False), U + "emblems/icon_pause": I.pause(),
    U + "tutorial/finger": I.finger(), U + "tutorial/arrow": I.arrow(),
}.items(): save(im, path)
save(S.backdrop(), "backgrounds/backdrop"); save(S.backdrop(castle=True), "backgrounds/backdrop_castle")
for k, im in S.tiles().items(): save(im, "backgrounds/levels/tile_" + k)
for k, im in S.cards().items(): save(im, U + "story/" + k)
for k, im in S.emblems().items(): save(im, U + "emblems/" + k)
print("painted")

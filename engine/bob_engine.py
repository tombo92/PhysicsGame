# SCons options for Bob's slim Web export template (see godot/tools/build_engine.sh).
# Bob is a 2D game made of Controls and _draw() calls: no 3D, no physics
# server, no navigation, no XR, no advanced GUI, one TTF font, no image or
# audio files (sounds are synthesised, music is Ogg Vorbis). Everything else is switched off.
threads = "no"
production = "yes"
deprecated = "no"
disable_3d = "yes"
disable_physics_2d = "yes"
disable_physics_3d = "yes"
disable_navigation_2d = "yes"
disable_navigation_3d = "yes"
disable_xr = "yes"
disable_advanced_gui = "yes"
accesskit = "no"
brotli = "no"
minizip = "no"
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_freetype_enabled = "yes"
module_ogg_enabled = "yes"
module_vorbis_enabled = "yes"
module_text_server_fb_enabled = "yes"

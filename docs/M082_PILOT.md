# M08.2 VFX pilot (development only)
Source archives: Actions 50222354011 / artifact 17194221166 and 50286588904 / artifact 17221822656.
The checked-in WebP atlases are cropped, resized and packed by tools/build_m082_pilot.py; asset hashes are in assets/m082/manifest.json.
- Viktor Hahn: [Spell animation spritesheets](https://opengameart.org/content/spell-animation-spritesheets), CC BY 4.0. Original attribution in assets/m082/LICENSE-spell.txt. fire_cast, fire_flight, frost_burst, poison_burst, electric_impact. Modified by cropping, scaling, frame sampling and WebP packing.
- Unity Labs: [Free VFX image sequences](https://unity.com/blog/engine-platform/free-vfx-image-sequences-flipbooks), CC0. Explosion00, fire_impact; sampled 5x5 source, resized and packed.
- MAGICAL X SPIRAL: [Effekseer contributed effects](https://effekseer.github.io/en/contribute.html), CC0. Thunder2 texture, electric_arc; separated electric arc variants, alpha conversion and packing. Not a native Effekseer animation.
- MetaShinryu: [High resolution slash effects](https://opengameart.org/content/high-resolution-slash-effects), CC0. Three original Jab poses, resized and packed; not a full authored sequence.
Pilot mappings: soul_ember (cast/flight/hit), frost_nova (ground burst), vault_thunder (cast/chain/hit), corrosion_spear (cast/hit; existing flight remains), edge_thrust (directional thrust poses).
Native Effekseer 1.80.7 package downloaded and inspected, but native playback/Web compatibility not yet established; .efkproj legacy sources require conversion. Binbun not integrated.
All five mappings await actual video review and performance comparison; other 25 skills are unchanged. No production deployment authorized unless full milestone acceptance passes.

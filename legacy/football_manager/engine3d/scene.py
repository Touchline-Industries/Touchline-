"""Panda3D first-person office scene for Touchline.

All visible room geometry is authored locally from small procedural meshes, so
there are no model licences, network downloads or heavyweight asset packs.
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from panda3d.core import (
    AmbientLight, DirectionalLight, Fog, Geom, GeomNode, GeomTriangles,
    GeomVertexData, GeomVertexFormat, GeomVertexWriter, Material, NodePath,
    PointLight, Texture, TextureStage, TransparencyAttrib, Vec3, Vec4,
)


class OfficeScene:
    ROOM_X = 5.45
    ROOM_FRONT = -5.45
    ROOM_BACK = 7.05
    EYE_HEIGHT = 1.68

    def __init__(self, base, asset_dir: Path):
        self.base = base
        self.asset_dir = Path(asset_dir)
        self.root = base.render.attachNewNode("touchline_office")
        self.static_root = self.root.attachNewNode("static_geometry")
        self.dynamic_root = self.root.attachNewNode("dynamic_geometry")
        self.rng = random.Random(65)
        self.textures = {}
        self.interactables: dict[str, Vec3] = {}
        self.dust: list[tuple[NodePath, float, float, float]] = []
        self.rain: list[tuple[NodePath, float]] = []
        self.phone = None
        self.phone_light = None
        self.phone_ring_phase = 0.0
        self._load_textures()
        self._build_room()
        self._build_furniture()
        self._build_wall_details()
        self._build_lighting()
        self._build_atmosphere()
        # Merge static meshes by render state to reduce draw calls on integrated GPUs.
        self.static_root.flattenStrong()

    # -------------------------- procedural geometry -----------------------
    def _load_textures(self):
        """Load art textures, but never let a missing/unsupported image crash startup.

        Some Windows/Panda3D installations can reject an otherwise valid PNG
        (for example after an archive extraction or image-plugin issue).  In
        that case we create a tiny texture directly in Panda3D RAM.  This keeps
        the room fully usable and preserves its material palette.
        """
        for name in (
            "walnut", "floorboards", "dark_oak", "plaster", "cork",
            "paper", "brushed_metal", "rug", "night_glass",
        ):
            path = self.asset_dir / "textures" / f"{name}.png"
            tex = None
            if path.is_file():
                try:
                    tex = self.base.loader.loadTexture(str(path))
                except Exception as exc:
                    print(f"[Touchline] Texture '{path.name}' could not be decoded; using built-in material ({exc})")
            if tex is None:
                try:
                    tex = self._make_fallback_texture(name)
                except Exception as exc:
                    # Last-resort graceful degradation: the meshes still render
                    # with their vertex colours if a driver rejects RAM textures.
                    print(f"[Touchline] Built-in texture '{name}' unavailable; using flat material ({exc})")
                    continue
            try:
                tex.setWrapU(Texture.WMRepeat)
                tex.setWrapV(Texture.WMRepeat)
                tex.setAnisotropicDegree(16)
                # Mipmaps stop high-frequency texture detail from shimmering
                # when looking down the long floor and wall surfaces.
                tex.generateRamMipmapImages()
                tex.setMinfilter(Texture.FTLinearMipmapLinear)
                tex.setMagfilter(Texture.FTLinear)
            except Exception as exc:
                print(f"[Touchline][Graphics] Advanced filtering unavailable for {name}: {exc}")
                try:
                    tex.setMinfilter(Texture.FTLinear)
                    tex.setMagfilter(Texture.FTLinear)
                except Exception:
                    pass
            self.textures[name] = tex

    def _make_fallback_texture(self, name: str):
        """Generate a lightweight, repeating 128px material without image codecs."""
        size = 256
        palettes = {
            "walnut": (92, 53, 34),
            "floorboards": (83, 59, 43),
            "dark_oak": (39, 32, 29),
            "plaster": (137, 124, 105),
            "cork": (151, 99, 60),
            "paper": (205, 188, 153),
            "brushed_metal": (104, 116, 119),
            "rug": (78, 43, 43),
            "night_glass": (28, 48, 64),
        }
        base = palettes.get(name, (110, 100, 90))
        seed = sum((i + 1) * ord(ch) for i, ch in enumerate(name))
        pixels = bytearray(size * size * 3)
        is_wood = name in {"walnut", "floorboards", "dark_oak"}
        for y in range(size):
            for x in range(size):
                if name == "floorboards":
                    # A continuous floor needs a quiet grain, not dark repeated
                    # bands. Keep only low-amplitude pores and a little variation.
                    variation = 0.975 + 0.018 * math.sin(x * .075 + math.sin(y * .025))
                    variation += 0.010 * math.sin(x * .31 + y * .07)
                elif is_wood:
                    grain = math.sin(y * 0.39 + math.sin(x * 0.055 + seed) * 2.4
                                     + math.sin(y * 0.047) * 1.7)
                    variation = 0.84 + 0.13 * grain
                    variation += 0.035 * math.sin(x * 0.18 + y * 0.025)
                elif name == "brushed_metal":
                    variation = 0.94 + 0.045 * math.sin(y * 1.15 + seed)
                elif name == "night_glass":
                    variation = 0.86 + 0.12 * (y / (size - 1))
                else:
                    mottling = math.sin(x * 0.21 + seed) * math.sin(y * 0.17 - seed * .3)
                    variation = 0.91 + 0.075 * mottling
                noise = ((x * 17 + y * 31 + seed * 7) % 19 - 9) / 255.0
                offset = (y * size + x) * 3
                for channel, component in enumerate(base):
                    value = int(max(0, min(255, component * variation + noise * 255)))
                    pixels[offset + channel] = value
        tex = Texture(f"touchline_fallback_{name}")
        tex.setup2dTexture(size, size, Texture.TUnsignedByte, Texture.FRgb8)
        tex.setRamImage(bytes(pixels))
        tex.setWrapU(Texture.WMRepeat)
        tex.setWrapV(Texture.WMRepeat)
        tex.setMinfilter(Texture.FTLinear)
        tex.setMagfilter(Texture.FTLinear)
        return tex

    def box(self, name, pos, size, color=(1, 1, 1, 1), texture=None,
            parent=None, shininess=12.0, alpha=1.0):
        """Create a true six-face mesh box with normals and UV coordinates."""
        parent = parent or self.static_root
        sx, sy, sz = (float(v) / 2.0 for v in size)
        faces = [
            # Outward-wound faces. UV repetition follows each face's real-world
            # dimensions, so large surfaces retain texture detail instead of
            # stretching a single blurry image across the whole room.
            ([( -sx,-sy, sz),( sx,-sy, sz),( sx, sy, sz),(-sx, sy, sz)], (0,0,1), 1.0, (size[0], size[1])),
            ([(-sx, sy,-sz),( sx, sy,-sz),( sx,-sy,-sz),(-sx,-sy,-sz)], (0,0,-1), 1.0, (size[0], size[1])),
            ([( sx,-sy,-sz),( sx, sy,-sz),( sx, sy, sz),( sx,-sy, sz)], (1,0,0), 1.0, (size[1], size[2])),
            ([(-sx, sy,-sz),(-sx,-sy,-sz),(-sx,-sy, sz),(-sx, sy, sz)], (-1,0,0), 1.0, (size[1], size[2])),
            ([( sx, sy,-sz),(-sx, sy,-sz),(-sx, sy, sz),( sx, sy, sz)], (0,1,0), 1.0, (size[0], size[2])),
            ([(-sx,-sy,-sz),( sx,-sy,-sz),( sx,-sy, sz),(-sx,-sy, sz)], (0,-1,0), 1.0, (size[0], size[2])),
        ]
        fmt = GeomVertexFormat.getV3n3c4t2()
        vdata = GeomVertexData(name, fmt, Geom.UHStatic)
        vdata.setNumRows(24)
        vw = GeomVertexWriter(vdata, "vertex")
        nw = GeomVertexWriter(vdata, "normal")
        cw = GeomVertexWriter(vdata, "color")
        tw = GeomVertexWriter(vdata, "texcoord")
        tris = GeomTriangles(Geom.UHStatic)
        base_color = Vec4(*color)
        uv = ((0,0),(1,0),(1,1),(0,1))
        idx = 0
        for vertices, normal, shade, face_size in faces:
            if texture == "floorboards" and abs(normal[2]) > .9:
                # The floor texture already contains a complete staggered plank
                # layout. Repeating it many times creates an artificial striped
                # checkerboard; map one room-sized tile across this surface.
                repeat_u = repeat_v = 1.0
            else:
                repeat_u = max(1.0, min(18.0, float(face_size[0]) * .72))
                repeat_v = max(1.0, min(18.0, float(face_size[1]) * .72))
            for j, vertex in enumerate(vertices):
                vw.addData3(*vertex)
                nw.addData3(*normal)
                cw.addData4(base_color.x*shade, base_color.y*shade,
                            base_color.z*shade, base_color.w*alpha)
                tw.addData2(uv[j][0] * repeat_u, uv[j][1] * repeat_v)
            tris.addVertices(idx, idx+1, idx+2)
            tris.addVertices(idx, idx+2, idx+3)
            tris.closePrimitive()
            idx += 4
        geom = Geom(vdata)
        geom.addPrimitive(tris)
        node = GeomNode(name)
        node.addGeom(geom)
        path = parent.attachNewNode(node)
        path.setName(name)
        path.setPos(*pos)
        path.setTwoSided(True)
        if texture and texture in self.textures:
            path.setTexture(self.textures[texture], 1)
        mat = Material()
        # Surface response varies by material: polished metal catches a clean
        # highlight, timber has a soft satin sheen, and fabric/cork stay matte.
        material_specular = {
            "brushed_metal": Vec4(.62, .66, .68, 1),
            "walnut": Vec4(.22, .17, .12, 1),
            "dark_oak": Vec4(.13, .105, .085, 1),
            "paper": Vec4(.055, .048, .038, 1),
            "plaster": Vec4(.075, .075, .068, 1),
            "cork": Vec4(.06, .045, .03, 1),
            "rug": Vec4(.035, .03, .03, 1),
            "floorboards": Vec4(.18, .13, .09, 1),
        }.get(texture, Vec4(.20, .18, .15, 1))
        material_shine = float(shininess)
        if texture in {"rug", "paper", "plaster", "cork"}:
            material_shine = min(material_shine, 8.0)
        elif texture in {"walnut", "dark_oak", "floorboards"}:
            material_shine = min(material_shine, 24.0)
        mat.setShininess(max(4.0, material_shine * 1.25))
        mat.setSpecular(material_specular)
        path.setMaterial(mat, 1)
        if alpha < 1:
            path.setTransparency(TransparencyAttrib.MAlpha)
        return path

    def sphere(self, name, pos, radius, color=(1,1,1,1), parent=None, segments=20):
        parent = parent or self.static_root
        rings = max(6, segments//2)
        fmt = GeomVertexFormat.getV3n3c4t2()
        data = GeomVertexData(name, fmt, Geom.UHStatic)
        vw, nw = GeomVertexWriter(data,"vertex"), GeomVertexWriter(data,"normal")
        cw, tw = GeomVertexWriter(data,"color"), GeomVertexWriter(data,"texcoord")
        for r in range(rings+1):
            phi = math.pi*r/rings
            for s in range(segments+1):
                theta = 2*math.pi*s/segments
                n=(math.sin(phi)*math.cos(theta), math.sin(phi)*math.sin(theta), math.cos(phi))
                vw.addData3(*(radius*v for v in n)); nw.addData3(*n); cw.addData4(*color); tw.addData2(s/segments,r/rings)
        prim=GeomTriangles(Geom.UHStatic)
        for r in range(rings):
            for s in range(segments):
                a=r*(segments+1)+s; b=a+segments+1
                prim.addVertices(a,b,a+1); prim.addVertices(a+1,b,b+1)
        prim.closePrimitive(); geom=Geom(data); geom.addPrimitive(prim); node=GeomNode(name); node.addGeom(geom)
        result=parent.attachNewNode(node); result.setPos(*pos); result.setTwoSided(True)
        sphere_material = Material()
        sphere_material.setShininess(34)
        sphere_material.setSpecular(Vec4(.30, .26, .20, 1))
        result.setMaterial(sphere_material, 1)
        return result

    def cylinder(self, name, pos, radius, height, color=(1,1,1,1), parent=None, sides=24):
        parent=parent or self.static_root
        fmt=GeomVertexFormat.getV3n3c4t2(); data=GeomVertexData(name,fmt,Geom.UHStatic)
        vw,nw,cw,tw=[GeomVertexWriter(data,k) for k in ("vertex","normal","color","texcoord")]
        prim=GeomTriangles(Geom.UHStatic); half=height/2; col=Vec4(*color)
        # side vertices, independent normals for smooth cylindrical sides
        for z in (-half,half):
            for i in range(sides+1):
                a=2*math.pi*i/sides; n=(math.cos(a),math.sin(a),0)
                vw.addData3(radius*n[0],radius*n[1],z); nw.addData3(*n); cw.addData4(col.x,col.y,col.z,col.w); tw.addData2(i/sides,0 if z<0 else 1)
        for i in range(sides):
            a=i; b=i+1; c=sides+1+i; d=c+1
            prim.addVertices(a,b,c); prim.addVertices(b,d,c)
        # top/bottom caps
        for z, normal, reverse in ((half,(0,0,1),False),(-half,(0,0,-1),True)):
            center=data.getNumRows(); vw.addData3(0,0,z); nw.addData3(*normal); cw.addData4(col.x,col.y,col.z,col.w); tw.addData2(.5,.5)
            start=data.getNumRows()
            for i in range(sides):
                a=2*math.pi*i/sides; vw.addData3(radius*math.cos(a),radius*math.sin(a),z); nw.addData3(*normal); cw.addData4(col.x,col.y,col.z,col.w); tw.addData2(.5+.5*math.cos(a),.5+.5*math.sin(a))
            for i in range(sides):
                aa=start+i; bb=start+(i+1)%sides
                if reverse: prim.addVertices(center,bb,aa)
                else: prim.addVertices(center,aa,bb)
        prim.closePrimitive(); geom=Geom(data); geom.addPrimitive(prim); node=GeomNode(name); node.addGeom(geom)
        result=parent.attachNewNode(node); result.setPos(*pos); result.setTwoSided(True)
        cylinder_material = Material()
        cylinder_material.setShininess(42)
        cylinder_material.setSpecular(Vec4(.34, .30, .23, 1))
        result.setMaterial(cylinder_material, 1)
        return result

    def shadow_patch(self, name, pos, size, alpha=.19, parent=None, segments=36):
        """A soft radial contact shadow, used as a cheap complement to shadow maps."""
        parent = parent or self.static_root
        rings = (0.22, 0.48, 0.74, 1.0)
        alphas = (alpha, alpha * .72, alpha * .34, 0.0)
        fmt = GeomVertexFormat.getV3n3c4()
        data = GeomVertexData(name, fmt, Geom.UHStatic)
        data.setNumRows(1 + len(rings) * segments)
        vw = GeomVertexWriter(data, "vertex")
        nw = GeomVertexWriter(data, "normal")
        cw = GeomVertexWriter(data, "color")
        vw.addData3(0, 0, 0); nw.addData3(0, 0, 1); cw.addData4(.008, .006, .005, alpha)
        for ring, ring_alpha in zip(rings, alphas):
            for i in range(segments):
                angle = 2 * math.pi * i / segments
                vw.addData3(math.cos(angle) * size[0] * .5 * ring,
                            math.sin(angle) * size[1] * .5 * ring, 0)
                nw.addData3(0, 0, 1)
                cw.addData4(.008, .006, .005, ring_alpha)
        prim = GeomTriangles(Geom.UHStatic)
        for i in range(segments):
            nxt = (i + 1) % segments
            prim.addVertices(0, 1 + i, 1 + nxt)
        for ring_index in range(len(rings) - 1):
            inner_start = 1 + ring_index * segments
            outer_start = inner_start + segments
            for i in range(segments):
                nxt = (i + 1) % segments
                a, b = inner_start + i, inner_start + nxt
                c, d = outer_start + i, outer_start + nxt
                prim.addVertices(a, c, b); prim.addVertices(b, c, d)
        prim.closePrimitive()
        geom = Geom(data); geom.addPrimitive(prim)
        node = GeomNode(name); node.addGeom(geom)
        patch = parent.attachNewNode(node)
        patch.setPos(*pos); patch.setTransparency(TransparencyAttrib.MAlpha)
        patch.setDepthWrite(False); patch.setLightOff(1); patch.setTwoSided(True)
        patch.setBin("fixed", 1)
        return patch

    def _build_room(self):
        # Broad, uninterrupted planes make the room read as a physical space.
        self.box("floor_substructure",(0,.78,-.20),(10.95,12.65,.4),texture="dark_oak")
        self.box("floor_finish",(0,.78,.015),(10.8,12.5,.05),texture="floorboards")
        # Back and side walls; the front wall includes a visible door opening.
        self.box("rear_wall",(0,7.0,2.25),(10.95,.24,4.5),texture="plaster")
        self.box("left_wall",(-5.42,.78,2.25),(.24,12.4,4.5),texture="dark_oak")
        self.box("right_wall",(5.42,.78,2.25),(.24,12.4,4.5),texture="dark_oak")
        self.box("front_wall_left",(-3.55,-5.42,2.2),(3.7,.24,4.4),texture="dark_oak")
        self.box("front_wall_right",(3.25,-5.42,2.2),(4.35,.24,4.4),texture="dark_oak")
        self.box("front_lintel",(-.3,-5.42,4.10),(2.8,.24,.6),texture="dark_oak")
        # Heavy architectural beams, skirting and ceiling rafters.
        for x in (-5.22,-3.7,-2.0,0,2.0,3.7,5.22):
            self.box("ceiling_beam",(x,.78,4.30),(.17,12.25,.25),texture="walnut")
        # Skirting belongs at the wall edges, never as decorative rails across
        # the floor. The old repeated cross-room strips caused the barred-floor look.
        self.box("baseboard_back",(0,6.82,.16),(10.55,.10,.24),texture="walnut")
        self.box("baseboard_left",(-5.28,.78,.16),(.10,12.05,.24),texture="walnut")
        self.box("baseboard_right",(5.28,.78,.16),(.10,12.05,.24),texture="walnut")
        self.box("baseboard_front_left",(-3.55,-5.25,.16),(3.55,.10,.24),texture="walnut")
        self.box("baseboard_front_right",(3.25,-5.25,.16),(4.15,.10,.24),texture="walnut")
        # One continuous walking surface with quiet, fine-grain timber.
        # Door with inset panels and brass knob.
        self.box("door_slab",(0.15,-5.22,1.88),(1.75,.10,3.65),texture="walnut")
        for z in (.95,2.45):
            self.box("door_panel",(.15,-5.155,z),(1.28,.025,.86),texture="dark_oak")
        self.sphere("door_handle",(.82,-5.13,1.55),.075,(.72,.48,.18,1))
        # Ceiling panels and central dark trim.
        self.box("ceiling_panel",(0,.78,4.52),(10.8,12.4,.12),texture="plaster")
        self.box("ceiling_ridge",(0,1.0,4.40),(.18,11.9,.20),texture="walnut")

    def _build_furniture(self):
        # Soft grounding shadows add contact and depth without expensive AO.
        self.shadow_patch("desk_floor_shadow", (0, .72, .094), (5.10, 3.15), .22)
        self.shadow_patch("chair_floor_shadow", (0, 2.40, .094), (1.65, 1.55), .18)
        self.shadow_patch("bookcase_floor_shadow", (-4.78, -3.28, .045), (1.05, 3.35), .18)
        # A worn burgundy rug separates the work zone from the rest of the room.
        self.box("study_rug",(0,.55,.065),(6.25,5.75,.045),texture="rug")
        # Rug border and a restrained geometric pattern.
        for x in (-2.95,2.95): self.box("rug_border",(x,.55,.092),(.035,5.25,.008),(.55,.37,.22,1))
        for y in (-2.0,3.10): self.box("rug_border",(0,y,.092),(5.95,.035,.008),(.55,.37,.22,1))
        # Main walnut desk, with real thickness, apron, drawers and turned feet.
        for x in (-2.02,2.02):
            for y in (-.08,1.70):
                self.box("desk_leg",(x,y,.48),(.20,.20,.90),texture="walnut")
                self.box("desk_foot",(x,y,.09),(.27,.26,.12),texture="dark_oak")
        self.box("desk_apron",(0,-.10,.72),(4.25,.22,.42),texture="dark_oak")
        self.box("desk_top",(0,.78,.99),(4.55,2.25,.18),texture="walnut",shininess=22)
        self.box("desk_front_edge",(0,-.365,1.0),(4.62,.055,.16),(.43,.27,.16,1),texture="walnut")
        # Three drawer faces and small brass pulls.
        for i,x in enumerate((-1.40,-.47,.46)):
            self.box("drawer_face",(x,-.222,.70),(.78,.045,.25),texture="walnut")
            self.box("drawer_handle",(x,-.252,.70),(.20,.035,.045),(.70,.54,.28,1),shininess=70)
        # Desk chair, angled slightly toward the computer.
        self.box("chair_seat",(0,2.38,.60),(1.10,.92,.17),texture="dark_oak")
        self.box("chair_cushion",(0,2.32,.70),(.94,.72,.11),(.17,.21,.18,1))
        self.box("chair_back",(0,2.78,1.22),(1.06,.17,1.1),texture="walnut")
        for x in (-.45,.45):
            self.box("chair_back_stitch",(x,2.682,1.20),(.018,.012,.78),(.48,.31,.17,1))
        for x in (-.42,.42):
            for y in (2.05,2.68): self.box("chair_leg",(x,y,.31),(.09,.09,.58),texture="dark_oak")
        # Modern laptop: wider chassis, a clean keyboard deck and a distinct
        # front trackpad zone. The display is deliberately larger so it reads
        # clearly from the seated first-person interaction camera.
        self.box("laptop_base",(0,.04,1.115),(1.76,1.00,.075),(.60,.64,.66,1),texture="brushed_metal",shininess=92)
        self.box("laptop_front_lip",(0,-.455,1.12),(1.77,.035,.07),(.74,.77,.78,1),shininess=95)
        self.box("laptop_hinge",(0,.515,1.17),(1.62,.08,.09),(.31,.35,.37,1),shininess=90)
        self.box("laptop_display_shell",(0,.515,1.64),(1.76,.105,.98),(.48,.52,.54,1),texture="brushed_metal",shininess=78)
        self.box("laptop_bezel",(0,.453,1.64),(1.65,.018,.87),(.012,.020,.027,1),shininess=25)
        self.box("laptop_live_screen",(0,.440,1.64),(1.55,.012,.78),(.018,.043,.057,1),shininess=45)
        # In-world desktop elements on the display surface.
        self.box("screen_topbar",(0,.431,1.985),(1.48,.008,.045),(.055,.16,.18,1))
        self.box("screen_sidebar",(-.57,.429,1.65),(.26,.008,.62),(.035,.08,.10,1))
        self.box("screen_accent",(-.57,.420,1.89),(.13,.008,.025),(.25,.66,.59,1))
        for i in range(5):
            self.box("screen_row",(-.49,.422,1.77-i*.085),(.34,.006,.012),(.25,.36,.39,1))
        self.box("screen_chart",(.30,.425,1.68),(.78,.007,.43),(.045,.10,.12,1))
        for i,h in enumerate((.13,.22,.17,.32,.25,.36)):
            self.box("screen_chart_bar",(.03+i*.12,.415,1.48+h/2),(.062,.008,h),(.15,.53,.48,1))
        # Keyboard sits behind the trackpad instead of overlapping it.
        for row in range(4):
            for col in range(13):
                x=-.70+col*.116; y=.015+row*.102
                self.box("keyboard_key",(x,y,1.158),(.080,.064,.012),(.055,.068,.075,1),shininess=45)
        self.box("keyboard_spacebar",(0,-.012,1.158),(.34,.046,.012),(.075,.085,.09,1),shininess=45)
        self.box("trackpad_edge",(0,-.285,1.153),(.52,.235,.010),(.16,.19,.20,1))
        self.box("trackpad",(0,-.285,1.160),(.47,.195,.010),(.36,.40,.42,1),shininess=75)
        # Precision details catch the desk lamp: recessed hinge caps, a tiny
        # webcam, speaker perforations and a thin polished lower chassis edge.
        self.sphere("laptop_webcam",(0,.442,2.055),.014,(.035,.055,.065,1),segments=10)
        for side in (-1,1):
            self.box("laptop_speaker_slot",(side*.77,-.13,1.158),(.018,.28,.008),(.24,.27,.28,1))
        self.box("laptop_chassis_edge",(0,-.46,1.085),(1.72,.025,.018),(.30,.34,.35,1),shininess=85)
        self.box("desk_inlay",(0,-.29,1.075),(3.95,.012,.018),(.25,.16,.095,1),shininess=36)
        # Phone: sculpted desk base, cradle, handset, keypad and call indicator.
        self.phone=self.box("desk_phone",(1.68,-.02,1.105),(.54,.42,.16),(.18,.20,.20,1),texture="brushed_metal",parent=self.dynamic_root,shininess=55)
        self.box("phone_display",(1.68,-.20,1.195),(.29,.025,.075),(.025,.09,.085,1))
        for row in range(3):
            for col in range(3):
                self.box("phone_key",(1.55+col*.11,.00+row*.095,1.195),(.065,.055,.018),(.53,.55,.53,1),shininess=45)
        self.box("phone_cradle_left",(1.46,.20,1.25),(.09,.10,.13),(.13,.15,.15,1))
        self.box("phone_cradle_right",(1.90,.20,1.25),(.09,.10,.13),(.13,.15,.15,1))
        self.box("phone_handset",(1.68,.20,1.33),(.62,.13,.14),(.075,.09,.095,1),shininess=50)
        self.phone_light=self.sphere("phone_ring_light",(1.68,-.20,1.24),.035,(.95,.18,.10,1),parent=self.dynamic_root)
        # Paperwork, pen, mug and binders make the desktop feel occupied.
        self.box("notepad",(-1.42,-.02,1.085),(.66,.76,.045),texture="paper")
        for i in range(9): self.box("notepad_rule",(-1.42,-.34+i*.075,1.111),(.52,.006,.004),(.46,.43,.34,1))
        self.box("pen_body",(-1.55,.00,1.13),(.055,.55,.045),(.12,.18,.20,1),shininess=60)
        self.sphere("pen_tip",(-1.55,-.28,1.13),.026,(.72,.59,.37,1))
        self.cylinder("coffee_mug",(-1.75,.85,1.17),.15,.28,(.19,.22,.20,1))
        self.cylinder("coffee_surface",(-1.75,.85,1.315),.12,.012,(.06,.04,.025,1))
        self.box("binder_1",(1.75,1.0,1.10),(.48,.65,.18),(.36,.18,.15,1),texture="dark_oak")
        self.box("binder_2",(1.77,1.0,1.255),(.46,.62,.13),(.15,.24,.23,1),texture="walnut")
        # Brass desk lamp with articulated stem and wide shade.
        self.cylinder("lamp_base",(-1.72,1.45,1.105),.24,.08,(.52,.36,.18,1))
        self.box("lamp_stem",(-1.72,1.45,1.42),(.07,.07,.62),(.56,.39,.20,1),shininess=65)
        self.box("lamp_arm",(-1.48,1.45,1.72),(.48,.065,.065),(.56,.39,.20,1),shininess=65)
        self.cylinder("lamp_shade",(-1.25,1.45,1.70),.23,.24,(.31,.22,.13,1),sides=12)
        self.cylinder("lamp_diffuser",(-1.25,1.45,1.565),.16,.025,(1.0,.72,.39,1))
        # Small in-world career reference card on the desk.
        self.box("manager_card",(.78,1.52,1.10),(.42,.36,.045),texture="paper")
        self.box("manager_card_line",(.78,1.52,1.1245),(.26,.012,.004),(.29,.25,.19,1))
        # Interactable positions are intentionally within reach from their side of the desk.
        self.interactables = {
            "laptop": Vec3(0, .12, 1.56),
            "phone": Vec3(1.68, -.02, 1.15),
            "board": Vec3(0, 6.72, 2.55),
        }

    def _build_wall_details(self):
        # Career board with a brass frame, pinned reports, string and a fixture strip.
        self.box("career_board_frame",(0,6.82,2.72),(4.15,.20,2.45),texture="walnut")
        self.box("career_board_cork",(0,6.70,2.72),(3.88,.045,2.18),texture="cork")
        # Pinned paper notes in staggered sizes, each with little printed lines.
        note_specs=[(-1.36,3.15,.74,.66),(-.46,3.12,.70,.74),(.45,3.17,.76,.62),(1.35,3.06,.74,.80),(-.91,2.22,.92,.48),(.65,2.18,1.05,.50)]
        for i,(x,z,w,h) in enumerate(note_specs):
            self.box("career_note",(x,6.664,z),(w,.025,h),texture="paper")
            for j in range(3):
                self.box("career_note_print",(x-.08,6.645,z+h*.20-j*.105),(w*.62,.008,.012),(.34,.30,.23,1))
            self.sphere("brass_pin",(x+w*.34,6.62,z+h*.35),.045,(.68,.45,.18,1))
        # Crossing red thread connects pinned pieces.
        self.box("career_thread",(-.05,6.63,2.61),(2.6,.012,.018),(.48,.16,.13,1))
        # Small schedule strip below the cork panel.
        self.box("board_schedule_strip",(0,6.68,1.48),(2.7,.05,.18),(.10,.15,.15,1))
        for i in range(7): self.box("schedule_tick",(-1.12+i*.37,6.645,1.48),(.025,.01,.085),(.63,.48,.29,1))
        # Left-wall rainy window, with a real thick sill and mullions.
        self.box("window_recess",(-5.24,2.55,2.62),(.16,2.55,2.22),texture="walnut")
        self.box("window_glass",(-5.135,2.55,2.62),(.025,2.24,1.91),texture="night_glass",alpha=.94)
        for y in (1.38,3.72): self.box("window_vertical_frame",(-5.09,y,2.62),(.12,.13,2.15),texture="walnut")
        for z in (1.56,3.68): self.box("window_horizontal_frame",(-5.09,2.55,z),(.12,2.48,.13),texture="walnut")
        self.box("window_mullion_v",(-5.07,2.55,2.62),(.10,.055,1.95),(.35,.25,.16,1))
        self.box("window_mullion_h",(-5.07,2.55,2.62),(.10,2.35,.055),(.35,.25,.16,1))
        # Left-side bookcase: a grounded, freestanding cabinet against the front-left
        # wall. Every upright, shelf and book is dimensioned in world axes and the
        # books' bottoms are seated directly on each shelf surface.
        shelf_y = -3.28
        self.box("bookcase_back", (-5.18, shelf_y, 1.82), (.20, 2.48, 3.55), texture="dark_oak")
        for side_y in (shelf_y - 1.22, shelf_y + 1.22):
            self.box("bookcase_side", (-4.96, side_y, 1.82), (.62, .12, 3.55), texture="dark_oak")
        self.box("bookcase_base", (-4.96, shelf_y, .19), (.66, 2.48, .24), texture="dark_oak")
        self.box("bookcase_top", (-4.96, shelf_y, 3.62), (.66, 2.48, .16), texture="walnut")
        shelf_levels = ((.63, .68), (1.73, 1.78), (2.83, 2.88))
        for shelf_index, (shelf_center_z, shelf_top_z) in enumerate(shelf_levels):
            self.box("bookcase_shelf", (-4.96, shelf_y, shelf_center_z), (.64, 2.38, .10), texture="walnut")
            self.box("bookcase_shelf_lip", (-4.625, shelf_y, shelf_center_z + .012), (.035, 2.34, .075), texture="dark_oak")
        book_colors = [(.42,.18,.14,1),(.17,.27,.24,1),(.54,.39,.20,1),(.20,.24,.32,1),(.40,.34,.22,1)]
        for level, (_, shelf_top_z) in enumerate(shelf_levels):
            for i in range(7):
                y = shelf_y - .88 + i * .285
                height = .53 + (i % 3) * .055
                width = .205 if i % 2 else .22
                book_center_z = shelf_top_z + height / 2.0
                spine = self.box("book_spine", (-4.77, y, book_center_z), (.29, width, height),
                                 book_colors[(i + level) % len(book_colors)], texture="walnut")
                spine.setR((i % 3 - 1) * .35)
                # Foil is on the visible spine face and follows the book centre.
                self.box("book_foil", (-4.615, y, book_center_z + .10), (.012, width*.62, .018), (.68,.49,.25,1))
        # Framed football tactics sketch on the right wall.
        self.box("tactics_frame",(5.18,-.35,2.65),(.18,1.55,1.30),texture="walnut")
        self.box("tactics_board",(5.075,-.35,2.65),(.025,1.32,1.08),(.10,.18,.15,1))
        for z in (2.34,2.96): self.box("tactics_line",(5.05,-.35,z),(.012,1.05,.012),(.73,.78,.61,1))
        for y in (-.79,-.35,.09): self.sphere("tactics_magnet",(5.035,y,2.65),.045,(.72,.46,.23,1))
        # Framed club scarf and a little pennant on the rear wall.
        self.box("scarf_frame",(-3.75,6.80,2.90),(1.15,.18,.78),texture="walnut")
        self.box("old_scarf",(-3.75,6.69,2.90),(.96,.025,.58),(.43,.12,.12,1))
        for x in (-4.0,-3.75,-3.5): self.box("scarf_stripe",(x,6.665,2.90),(.055,.01,.56),(.78,.67,.43,1))
        # Wall sconces are actually attached to the two side walls instead of
        # hovering half a metre into the room.
        for side in (-1, 1):
            self.box("wall_sconce_mount", (side * 5.20, 5.30, 3.10), (.20,.30,.38), texture="walnut")
            self.sphere("wall_sconce_glow", (side * 5.06, 5.10, 3.10), .105, (1.0,.67,.35,1))
        # Trophy shelf is fastened flush to the left wall. Two brackets touch
        # both the wall and the underside of the shelf; display pieces sit on it.
        self.box("trophy_shelf", (-5.05,-1.0,1.62), (.50,1.35,.12), texture="walnut")
        for bracket_y in (-1.48, -.52):
            self.box("trophy_shelf_bracket", (-5.11, bracket_y, 1.515), (.38,.10,.09), texture="dark_oak")
        self.cylinder("trophy_base",(-4.96,-1.0,1.725),.11,.09,(.72,.52,.25,1))
        self.cylinder("trophy_cup",(-4.96,-1.0,1.91),.15,.28,(.78,.59,.29,1),sides=16)
        for i in range(3):
            self.sphere("medal",(-4.96,-.58+i*.28,1.758),.078,(.74,.52,.24,1),segments=16)

    def _build_lighting(self):
        # Filmic cabin lighting: restrained neutral bounce, one soft warm key,
        # cool window fill and local practical lights. Avoid the previous
        # combination of very bright point lights that made surfaces wash out.
        ambient = AmbientLight("cabin_ambient")
        ambient.setColor(Vec4(.205, .215, .220, 1))
        self.root.setLight(self.root.attachNewNode(ambient))

        key = DirectionalLight("soft_overhead")
        key.setColor(Vec4(.60, .57, .50, 1))
        key.setDirection(Vec3(-.45, -.75, -2.0))
        shadow_enabled = False
        try:
            key.setShadowCaster(True, 2048, 2048)
            shadow_enabled = True
            key.getLens().setFilmSize(12.5, 12.5)
            key.getLens().setNearFar(.1, 25.0)
        except Exception as exc:
            print(f"[Touchline][Graphics] Shadow map unavailable; using contact shadows: {exc}")
            try:
                key.setShadowCaster(False)
            except Exception:
                pass
        key_np = self.root.attachNewNode(key)
        key_np.setPos(1.0, -2.0, 6.5)
        self.root.setLight(key_np)

        # The desk practical is local and warm, with a short radius to keep
        # the desk and hands/props bright without bleaching the entire cabin.
        lamp = PointLight("desk_lamp_light")
        lamp.setColor(Vec4(.92, .57, .29, 1))
        lamp.setAttenuation(Vec3(1, .18, .060))
        lamp_np = self.root.attachNewNode(lamp)
        lamp_np.setPos(-1.25, 1.35, 1.58)
        self.root.setLight(lamp_np)

        window = PointLight("window_moonlight")
        window.setColor(Vec4(.28, .43, .61, 1))
        window.setAttenuation(Vec3(1, .055, .020))
        win_np = self.root.attachNewNode(window)
        win_np.setPos(-4.95, 2.55, 2.95)
        self.root.setLight(win_np)

        # Gentle cool rim on the back of props; intentionally low-power.
        fill = DirectionalLight("cool_window_fill")
        fill.setColor(Vec4(.105, .145, .19, 1))
        fill.setDirection(Vec3(.65, -.20, -.35))
        fill_np = self.root.attachNewNode(fill)
        self.root.setLight(fill_np)

        # A dim central bounce keeps the room readable away from the desk.
        ceiling = PointLight("ceiling_bounce")
        ceiling.setColor(Vec4(.27, .24, .19, 1))
        ceiling.setAttenuation(Vec3(1, .045, .012))
        ceiling_np = self.root.attachNewNode(ceiling)
        ceiling_np.setPos(.2, 3.25, 3.75)
        self.root.setLight(ceiling_np)

        for side in (-1, 1):
            sconce_light = PointLight(f"wall_amber_{'left' if side < 0 else 'right'}")
            sconce_light.setColor(Vec4(.30, .18, .09, 1))
            sconce_light.setAttenuation(Vec3(1, .18, .05))
            sconce_np = self.root.attachNewNode(sconce_light)
            sconce_np.setPos(side * 5.00, 5.05, 3.28)
            self.root.setLight(sconce_np)

        fog = Fog("cabin_depth")
        fog.setColor(.032, .041, .050)
        fog.setLinearRange(15, 30)
        self.base.render.setFog(fog)
        try:
            self.base.render.setShaderAuto()
            print(f"[Touchline][Graphics] Soft cabin lighting enabled; shadow map: {'on' if shadow_enabled else 'contact-only'}")
        except Exception as exc:
            print(f"[Touchline][Graphics] Shader pipeline unavailable; fixed-function fallback: {exc}")
            try:
                self.base.render.clearShader()
                if shadow_enabled:
                    key.setShadowCaster(False)
            except Exception:
                pass

    def _build_atmosphere(self):
        # Rain trails sit just inside the window; they drift downward slowly.
        for _ in range(28):
            y=self.rng.uniform(1.48,3.62); z=self.rng.uniform(1.72,3.55)
            length=self.rng.uniform(.07,.24)
            node=self.box("rain_streak",(-5.105,y,z),(.012,.008,length),(.42,.64,.72,.35),parent=self.dynamic_root,alpha=.28)
            node.setTransparency(TransparencyAttrib.MAlpha)
            self.rain.append((node,length))
        # Fine dust motes drift through the desk lamp's warm beam.
        for _ in range(20):
            x=self.rng.uniform(-2.5,2.3); y=self.rng.uniform(-.3,3.2); z=self.rng.uniform(.9,3.1)
            radius=self.rng.uniform(.008,.018)
            node=self.sphere("dust_mote",(x,y,z),radius,(.78,.62,.38,.52),parent=self.dynamic_root,segments=8)
            node.setTransparency(TransparencyAttrib.MAlpha)
            self.dust.append((node,x,y,z))

    def set_call_ringing(self, ringing: bool):
        if self.phone_light:
            if ringing:
                self.phone_light.setColorScale(1.35, .45, .30, 1)
            else:
                self.phone_light.setColorScale(1,1,1,1)

    def update(self, dt: float, ringing: bool = False):
        self.phone_ring_phase += dt
        if self.phone and ringing:
            shake=math.sin(self.phone_ring_phase*24.0)*.018
            self.phone.setZ(1.105+abs(shake))
            self.phone.setH(math.sin(self.phone_ring_phase*17.0)*1.2)
            if self.phone_light:
                pulse=.60+.4*(.5+.5*math.sin(self.phone_ring_phase*13.0))
                self.phone_light.setColorScale(1.0,.35*pulse,.22*pulse,1)
        elif self.phone:
            self.phone.setZ(1.105); self.phone.setH(0)
            if self.phone_light: self.phone_light.setColorScale(1,1,1,1)
        for node,length in self.rain:
            z=node.getZ()-.48*dt
            if z < 1.68: z=3.57+self.rng.random()*.10
            node.setZ(z)
        for i,(node,x,y,z) in enumerate(self.dust):
            phase=self.phone_ring_phase*.45+i*.83
            node.setPos(x+math.sin(phase)*.035,y+math.cos(phase*.7)*.025,z+math.sin(phase*1.1)*.045)

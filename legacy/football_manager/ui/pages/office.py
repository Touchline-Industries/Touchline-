"""First-person, lightweight software-rendered office scene for Touchline.

The office intentionally uses Qt's painter rather than a heavyweight 3D engine.
It provides a true eye-level camera, mouse look, smooth acceleration, collision,
head motion, low-poly geometry, warm lighting and close-up interaction prompts.
"""
from __future__ import annotations

from math import cos, sin, sqrt, pi
from typing import Iterable

from PySide6.QtCore import Qt, Signal, QPointF, QTimer, QRectF
from PySide6.QtGui import (
    QColor,
    QCursor,
    QFont,
    QLinearGradient,
    QRadialGradient,
    QPainter,
    QPen,
    QBrush,
    QPolygonF,
)
from PySide6.QtWidgets import QWidget, QVBoxLayout, QLabel, QHBoxLayout


class OfficeScene(QWidget):
    """A small first-person room with deliberately restrained rendering cost."""

    laptop_clicked = Signal()
    phone_clicked = Signal()
    board_clicked = Signal()

    EYE_HEIGHT = 1.62
    ROOM_X = 3.65
    ROOM_BACK = 6.25
    DESK_BOUNDS = (-1.58, 1.58, 2.18, 3.52)

    def __init__(self):
        super().__init__()
        self.setMinimumSize(760, 480)
        self.setFocusPolicy(Qt.FocusPolicy.StrongFocus)
        self.setMouseTracking(True)

        # World coordinates: +Z points into the room; +X is the player's right.
        self.player_x = 0.0
        self.player_z = 0.18
        self.yaw = 0.0
        self.pitch = -0.14
        self.velocity_x = 0.0
        self.velocity_z = 0.0
        self.keys_down: set[int] = set()
        self.mouse_captured = False
        self._warping_mouse = False
        self.nearby: str | None = None
        self.target = "laptop"
        self.call_waiting = False
        self.career_status = "NO CLUB APPOINTMENT YET"
        self.instruction = "CLICK TO CAPTURE MOUSE   ·   WASD MOVE   ·   MOUSE LOOK   ·   E INTERACT"
        self.ring_phase = 0.0
        self.anim_time = 0.0
        self.walk_phase = 0.0
        self.is_moving = False
        self._last_tick = None
        self.transition_target = None
        self.transition_elapsed = 0.0
        self.transition_duration = 0.34

        self.timer = QTimer(self)
        self.timer.timeout.connect(self._tick)
        self.timer.start(16)
        self.setAttribute(Qt.WidgetAttribute.WA_OpaquePaintEvent, True)

    # ---------- Public state hooks ----------
    def set_career_status(self, text: str):
        self.career_status = text or "NO CLUB APPOINTMENT YET"
        self.update()

    def set_call_waiting(self, waiting: bool):
        self.call_waiting = bool(waiting)
        self.update()

    def set_instruction(self, text: str, target: str | None = None):
        self.instruction = text
        if target:
            self.target = target
        self.update()
        self.setFocus()

    # ---------- Camera and projection ----------
    def _project(self, x: float, y: float, z: float):
        camera_x, camera_z, camera_yaw = self.player_x, self.player_z, self.yaw
        transition = min(1.0, self.transition_elapsed / self.transition_duration) if self.transition_target else 0.0
        if transition:
            ease = transition * transition * (3.0 - 2.0 * transition)
            target_pos = {"laptop":(-.02,2.83), "phone":(1.06,2.78), "board":(1.15,5.62)}[self.transition_target]
            camera_x += (target_pos[0] - camera_x) * .18 * ease
            camera_z += .52 * ease
            desired_yaw = __import__("math").atan2(target_pos[0] - self.player_x, target_pos[1] - self.player_z)
            delta_yaw = (desired_yaw - camera_yaw + pi) % (2*pi) - pi
            camera_yaw += delta_yaw * .86 * ease
        dx = x - camera_x
        dz = z - camera_z
        sy, cy = sin(camera_yaw), cos(camera_yaw)
        forward = dx * sy + dz * cy
        right = dx * cy - dz * sy
        cp, sp = cos(self.pitch), sin(self.pitch)
        bob = (sin(self.walk_phase * 2.0) * .018) if self.is_moving else 0.0
        up = (y - (self.EYE_HEIGHT + bob)) * cp - forward * sp
        if forward <= 0.12:
            return None
        focal = min(self.width(), self.height()) * 0.92 * (1.0 + .34 * transition)
        horizon = self.height() * 0.475
        sx = self.width() * 0.5 + right * focal / forward
        sz = horizon - up * focal / forward
        return QPointF(sx, sz), forward

    def _poly3(self, painter: QPainter, points: Iterable[tuple[float, float, float]],
               fill, outline=None, width=1.0):
        projected = [self._project(*v) for v in points]
        if any(v is None for v in projected):
            return None
        pts = [v[0] for v in projected]
        painter.setBrush(QColor(fill))
        painter.setPen(QPen(QColor(outline or fill), width))
        painter.drawPolygon(QPolygonF(pts))
        return pts

    def _line3(self, painter: QPainter, a, b, color, width=1.0):
        pa, pb = self._project(*a), self._project(*b)
        if pa is None or pb is None:
            return
        painter.setPen(QPen(QColor(color), width))
        painter.drawLine(pa[0], pb[0])

    def _box(self, painter: QPainter, bounds, color, edge="#191713", edge_width=1.0):
        """Draw a shaded rectangular prism. Bounds = x0,x1,y0,y1,z0,z1."""
        x0, x1, y0, y1, z0, z1 = bounds
        faces = [
            ([(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)], QColor(color).darker(145), 1),
            ([(x0,y0,z0),(x0,y0,z1),(x0,y1,z1),(x0,y1,z0)], QColor(color).darker(128), 2),
            ([(x1,y0,z1),(x1,y0,z0),(x1,y1,z0),(x1,y1,z1)], QColor(color).darker(118), 3),
            ([(x0,y1,z0),(x0,y1,z1),(x1,y1,z1),(x1,y1,z0)], QColor(color).lighter(135), 4),
            ([(x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)], QColor(color).darker(165), 5),
            ([(x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0)], QColor(color).darker(138), 6),
        ]
        visible = []
        for vertices, shade, order in faces:
            proj = [self._project(*v) for v in vertices]
            if any(q is None for q in proj):
                continue
            depth = sum(q[1] for q in proj) / len(proj)
            visible.append((depth, vertices, shade, order))
        for _, vertices, shade, _ in sorted(visible, key=lambda item: item[0], reverse=True):
            self._poly3(painter, vertices, shade, edge, edge_width)

    def _quad(self, painter: QPainter, quad, fill, outline=None, width=1):
        self._poly3(painter, quad, fill, outline, width)

    def _quad_uv(self, painter: QPainter, quad, u0, v0, u1, v1, fill,
                 outline=None, width=1):
        """Draw a rectangle mapped into a four-corner laptop-screen quad."""
        bl, br, tr, tl = quad
        def interp(u, v):
            bottom = tuple(bl[i] * (1-u) + br[i] * u for i in range(3))
            top = tuple(tl[i] * (1-u) + tr[i] * u for i in range(3))
            return tuple(bottom[i] * (1-v) + top[i] * v for i in range(3))
        self._quad(painter, [interp(u0,v0), interp(u1,v0), interp(u1,v1), interp(u0,v1)], fill, outline, width)

    # ---------- Scene construction ----------
    def _draw_room(self, p: QPainter):
        # The room is closed and grounded: broad planes are cheaper than a 3D engine.
        self._poly3(p, [(-4.0,0,0.04),(4.0,0,0.04),(4.0,0,self.ROOM_BACK),(-4.0,0,self.ROOM_BACK)], "#463326", "#211a15", 2)
        self._poly3(p, [(-4.0,0,self.ROOM_BACK),(-4.0,3.7,self.ROOM_BACK),(4.0,3.7,self.ROOM_BACK),(4.0,0,self.ROOM_BACK)], "#302720", "#171410", 2)
        self._poly3(p, [(-4.0,0,0.04),(-4.0,3.7,0.04),(-4.0,3.7,self.ROOM_BACK),(-4.0,0,self.ROOM_BACK)], "#282521", "#151310", 2)
        self._poly3(p, [(4.0,0,0.04),(4.0,0,self.ROOM_BACK),(4.0,3.7,self.ROOM_BACK),(4.0,3.7,0.04)], "#211f1c", "#14120f", 2)
        self._poly3(p, [(-4.0,3.7,0.04),(4.0,3.7,0.04),(4.0,3.7,self.ROOM_BACK),(-4.0,3.7,self.ROOM_BACK)], "#292521", "#171410", 2)

        # A slightly uneven ceiling beam line and old timber wall panels.
        for x in (-3.6,-2.4,-1.2,0,1.2,2.4,3.6):
            self._line3(p, (x,0.06,self.ROOM_BACK-0.025), (x,3.55,self.ROOM_BACK-0.025), "#49382b", 1.4)
        for y in (0.32,0.72,1.12,1.52,1.92,2.32,2.72,3.12,3.52):
            self._line3(p, (-3.95,y,self.ROOM_BACK-0.02), (3.95,y,self.ROOM_BACK-0.02), "#3c3028", 1.0)
        self._box(p, (-3.95,3.95,0.0,0.22,5.99,6.15), "#34251c", "#171410", 1.2)

        # Receding floorboards with restrained seams and nail heads.
        for z in [0.45 + i*0.43 for i in range(14)]:
            self._line3(p, (-3.9,0.012,z), (3.9,0.012,z), "#664a34", 1.15)
        for x in [-3.25,-2.45,-1.65,-.85,-.05,.75,1.55,2.35,3.15]:
            self._line3(p, (x,0.014,0.12), (x,0.014,6.05), "#35261d", 1.0)
        # Fine grain marks, not enough to create visual noise.
        for i in range(14):
            z = 0.55 + (i % 7) * .76
            x = -3.4 + (i * .91) % 6.7
            self._line3(p, (x,0.016,z), (x+.34,0.016,z+.05), "#74543a", .7)

    def _draw_window(self, p: QPainter):
        # Rainy cold-blue window on the left wall, surrounded by thick dark wood.
        x = -3.965
        self._quad(p, [(x,1.34,3.45),(x,1.34,5.30),(x,3.14,5.30),(x,3.14,3.45)], "#111d25", "#130f0c", 9)
        self._quad(p, [(x+.012,1.43,3.56),(x+.012,1.43,5.18),(x+.012,3.04,5.18),(x+.012,3.04,3.56)], "#243c46", "#92744f", 2)
        self._line3(p, (x+.02,1.44,4.36), (x+.02,3.03,4.36), "#9d835e", 4)
        self._line3(p, (x+.02,2.22,3.56), (x+.02,2.22,5.18), "#9d835e", 4)
        # Blue moonlight reflected as a slim beam on the floor.
        self._poly3(p, [(-3.72,.018,3.55),(-1.45,.018,4.55),(-1.15,.018,5.45),(-3.72,.018,4.85)], "#384d50")
        for i in range(12):
            z = 3.64 + (i * .127) % 1.45
            y = 1.58 + (i * .23) % 1.25
            self._line3(p, (x+.026,y,z), (x+.026,y-.12,z+.025), "#90a6a4", .6)

    def _draw_wall_props(self, p: QPainter):
        # Career board: layered cork, brass pins and paper notes catch warm light.
        self._box(p, (-.05,2.88,1.60,3.36,5.72,5.92), "#76563a", "#b28a58", 2.2)
        self._quad(p, [(-.0,1.69,5.70),(2.82,1.69,5.70),(2.82,3.27,5.70),(-.0,3.27,5.70)], "#9a7751", "#2b2017", 1)
        self._quad(p, [(.12,1.82,5.685),(2.70,1.82,5.685),(2.70,3.14,5.685),(.12,3.14,5.685)], "#7b5839", "#b38b59", 1)
        # Paper cards: restrained labels are part of the room, not another HUD.
        notes = [
            ((.27,2.22,5.66),(.90,2.88,5.66),"#d7c7a4"),
            ((1.02,2.22,5.66),(1.68,2.88,5.66),"#b9c1ae"),
            ((1.80,2.22,5.66),(2.48,2.88,5.66),"#d0b49a"),
        ]
        for (x0,y0,z0),(x1,y1,z1),tone in notes:
            self._quad(p, [(x0,y0,z0),(x1,y0,z1),(x1,y1,z1),(x0,y1,z0)], tone, "#6a5034", 1)
            self._line3(p, (x0+.08,y1-.15,z0-.012), (x1-.08,y1-.15,z1-.012), "#74624b", 1)
            self._line3(p, (x0+.08,y1-.29,z0-.014), (x1-.13,y1-.29,z1-.014), "#88755c", .8)
            pin = self._project((x0+x1)/2,y1-.04,5.64)
            if pin:
                p.setPen(QPen(QColor("#6a1f19"),1)); p.setBrush(QColor("#c68d57")); p.drawEllipse(pin[0],3.2,3.2)
        # Small framed team photograph above the desk.
        self._box(p, (-2.45,-1.25,2.24,3.24,5.70,5.88), "#4b3829", "#b18a58", 1.5)
        self._quad(p, [(-2.37,2.32,5.68),(-1.33,2.32,5.68),(-1.33,3.16,5.68),(-2.37,3.16,5.68)], "#1e3030", "#d0ad75", 1)
        # Silhouette of a pitch under stadium lights.
        self._quad(p, [(-2.30,2.38,5.66),(-1.40,2.38,5.66),(-1.40,2.75,5.66),(-2.30,2.75,5.66)], "#59674b")
        self._line3(p, (-1.85,2.4,5.65), (-1.85,2.73,5.65), "#d7d0ad", .8)
        self._line3(p, (-2.25,2.56,5.65), (-1.45,2.56,5.65), "#d7d0ad", .8)
        # Narrow shelf and stacked books.
        self._box(p, (-3.58,-2.15,2.12,2.22,4.62,5.45), "#513a28", "#231a13", 1.2)
        for i, tone in enumerate(("#5e3830", "#43534b", "#a47b49", "#303a43")):
            self._box(p, (-3.50+i*.28,-3.28+i*.28,2.22,2.63,4.80,5.22), tone, "#251c15", .7)

    def _draw_desk(self, p: QPainter):
        # Warm pool of light on the floor and desktop (soft, inexpensive gradient).
        lamp = self._project(1.10,1.12,2.85)
        if lamp:
            g = QRadialGradient(lamp[0], max(40,self.height()*.23))
            g.setColorAt(0,QColor(221,157,84,55)); g.setColorAt(.55,QColor(205,140,70,18)); g.setColorAt(1,QColor(205,140,70,0))
            p.setPen(Qt.PenStyle.NoPen); p.setBrush(QBrush(g)); p.drawEllipse(QRectF(lamp[0].x()-self.height()*.25,lamp[0].y()-self.height()*.25,self.height()*.5,self.height()*.5))

        # Desk legs and heavy walnut apron.
        for x in (-1.34,1.34):
            for z in (2.35,3.35):
                self._box(p, (x-.095,x+.095,0.08,.86,z-.09,z+.09), "#3f2b1d", "#1b1510", 1)
        self._box(p, (-1.58,1.58,.70,.86,2.20,3.52), "#513722", "#1e1711", 1.2)
        self._box(p, (-1.69,1.69,.86,.98,2.14,3.57), "#805936", "#2b1e15", 1.4)
        self._box(p, (-1.42,1.38,.77,.82,2.105,2.17), "#4b3423", "#1e1711", .8)
        # Drawer faces and brass handles, turned toward the player.
        for x in (-.92,-.08,.76):
            self._quad(p, [(x,.70,2.105),(x+.72,.70,2.105),(x+.72,.82,2.105),(x,.82,2.105)], "#68472d", "#2c2017", .8)
            self._line3(p, (x+.28,.766,2.09), (x+.45,.766,2.09), "#c19a64", 2)

        # Desktop accessories: notebook, pencil, mug and a small desk lamp.
        self._box(p, (-1.37,-.92,.995,1.025,2.62,3.18), "#d0c3a7", "#4f4535", .6)
        for y in (1.005,1.012,1.019):
            self._line3(p, (-1.31,y,2.70), (-.98,y,3.08), "#807662", .5)
        self._line3(p, (-1.30,1.04,3.20), (-.98,1.04,2.83), "#b8874f", 2)
        self._box(p, (1.12,1.38,.98,1.18,3.00,3.24), "#252a28", "#0d1110", .8)
        # mug rim
        self._line3(p, (1.12,1.17,3.12),(1.38,1.17,3.12),"#b4a18a",1.4)
        # Lamp base, stem and shade; the lamp is not a bright spotlight.
        self._box(p, (1.18,1.54,.99,1.045,2.40,2.72), "#34322c", "#171714", .8)
        self._line3(p, (1.36,1.03,2.52),(1.36,1.72,2.52),"#78694e",3)
        self._box(p, (1.08,1.64,1.68,1.80,2.48,2.65), "#a47b49", "#3a2b1b", 1)

    def _draw_laptop(self, p: QPainter):
        # Premium, slim metal chassis: no chunky plastic silhouette.
        self._box(p, (-.64,.64,.995,1.045,2.48,3.18), "#9ba6a5", "#262c2d", .8)
        self._quad(p, [(-.57,1.047,2.52),(.57,1.047,2.52),(.64,1.047,3.16),(-.64,1.047,3.16)], "#778586", "#d4d8d1", .7)
        # Keyboard grid, deliberately understated and visible when close.
        for row in range(4):
            z = 2.63 + row*.105
            self._line3(p, (-.49,1.053,z), (.49,1.053,z), "#394344", .65)
        for col in range(11):
            x = -.46 + col*.092
            self._line3(p, (x,1.054,2.62), (x,1.054,2.96), "#465252", .5)
        self._quad(p, [(-.20,1.055,3.00),(.20,1.055,3.00),(.22,1.055,3.12),(-.22,1.055,3.12)], "#899394", "#5b6767", .7)

        # Upright screen assembly. The display's four corners are also used to
        # project a tiny, readable-at-close-range Touchline desktop UI.
        screen = [(-.59,1.055,2.95),(.59,1.055,2.95),(.57,1.89,3.15),(-.57,1.89,3.15)]
        self._quad(p, screen, "#111718", "#303a3b", 4.0)
        inner = [(-.545,1.105,2.965),(.545,1.105,2.965),(.527,1.84,3.13),(-.527,1.84,3.13)]
        self._quad(p, inner, "#0b1218", "#667174", .8)
        self._quad_uv(p, inner, 0, .84, 1, 1, "#172531")
        self._quad_uv(p, inner, 0, 0, .23, .84, "#141f28")
        self._quad_uv(p, inner, .23, 0, 1, .84, "#111b25")
        # Brand line + sidebar accent.
        self._quad_uv(p, inner, .045, .895, .22, .96, "#b8e07a")
        self._quad_uv(p, inner, .035, .74, .19, .78, "#789b56")
        self._quad_uv(p, inner, .035, .64, .18, .67, "#50634b")
        self._quad_uv(p, inner, .035, .54, .18, .57, "#50634b")
        self._quad_uv(p, inner, .035, .44, .18, .47, "#50634b")
        # Dashboard cards and an understated green form line.
        for u0,u1 in ((.28,.49),(.53,.74),(.78,.96)):
            self._quad_uv(p, inner, u0,.62,u1,.77,"#1c2a35","#344654",.45)
            self._quad_uv(p, inner, u0,.47,u1,.49,"#526c4b")
        self._quad_uv(p, inner, .28,.17,.94,.39,"#192833","#344654",.4)
        for i in range(5):
            self._quad_uv(p, inner, .31,.33-i*.032,.89,.337-i*.032,"#43545a")
        # Tiny logo dot and camera lens.
        center = self._project(0,1.865,3.142)
        if center:
            p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor("#b7d58f")); p.drawEllipse(center[0],1.5,1.5)

    def _draw_phone(self, p: QPainter):
        # Desk handset with individual cradle, speaker bar and physical buttons.
        shake = sin(self.ring_phase*2*pi)*.018 if self.call_waiting else 0.0
        self._box(p, (.79,1.34,.99,1.13,2.56,2.95), "#222728", "#111515", 1)
        self._box(p, (.83,1.30,1.13,1.18,2.60,2.91), "#343a39", "#161a19", .7)
        self._quad(p, [(.82+shake,1.185,2.55),(1.31+shake,1.185,2.55),(1.31+shake,1.185,2.67),(.82+shake,1.185,2.67)], "#171d1d", "#686f69", .7)
        for row in range(3):
            for col in range(3):
                x=.93+col*.115; z=2.70+row*.07
                self._box(p,(x,x+.055,1.187,1.195,z,z+.035),"#9a9c91","#282d2b",.35)
        # Receiver is a curved-looking two-piece handset resting on the base.
        self._box(p, (.79+shake,1.34+shake,1.20,1.27,2.77,2.90), "#111718", "#050809", .8)
        self._box(p, (.77+shake,.86+shake,1.15,1.28,2.78,2.91), "#202626", "#080b0b", .8)
        self._box(p, (1.27+shake,1.36+shake,1.15,1.28,2.78,2.91), "#202626", "#080b0b", .8)
        dot=self._project(1.055,1.205,2.72)
        if dot:
            p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor("#e78d66" if self.call_waiting else "#637b67")); p.drawEllipse(dot[0],2.1,2.1)
        if self.call_waiting:
            handset=self._project(1.05,1.42,2.82)
            if handset:
                pulse=16 + (self.ring_phase%1.0)*9
                g=QRadialGradient(handset[0],pulse*2.4)
                g.setColorAt(0,QColor(232,127,91,105)); g.setColorAt(1,QColor(232,127,91,0))
                p.setPen(Qt.PenStyle.NoPen); p.setBrush(QBrush(g)); p.drawEllipse(handset[0],pulse*2.4,pulse*2.4)

    def _draw_room_objects(self, p: QPainter):
        self._draw_wall_props(p)
        self._draw_desk(p)
        self._draw_laptop(p)
        self._draw_phone(p)

    # ---------- Frame loop and movement ----------
    def _tick(self):
        from time import perf_counter
        current = perf_counter()
        if self._last_tick is None:
            self._last_tick = current
            return
        dt = max(0.001, min(.04, current-self._last_tick))
        self._last_tick = current
        self.anim_time += dt
        if self.call_waiting:
            self.ring_phase += dt*1.65
        if self.transition_target:
            self.transition_elapsed += dt
            if self.transition_elapsed >= self.transition_duration:
                destination = self.transition_target
                self.transition_target = None
                self.transition_elapsed = 0.0
                self.update()
                {"laptop":self.laptop_clicked,"phone":self.phone_clicked,"board":self.board_clicked}[destination].emit()
                return

        forward = (1 if Qt.Key.Key_W in self.keys_down or Qt.Key.Key_Up in self.keys_down else 0) - (1 if Qt.Key.Key_S in self.keys_down or Qt.Key.Key_Down in self.keys_down else 0)
        strafe = (1 if Qt.Key.Key_D in self.keys_down or Qt.Key.Key_Right in self.keys_down else 0) - (1 if Qt.Key.Key_A in self.keys_down or Qt.Key.Key_Left in self.keys_down else 0)
        magnitude = sqrt(forward*forward + strafe*strafe)
        if magnitude:
            forward /= magnitude; strafe /= magnitude
        sy, cy = sin(self.yaw), cos(self.yaw)
        desired_x = (strafe*cy + forward*sy)
        desired_z = (-strafe*sy + forward*cy)
        sprint = Qt.Key.Key_Shift in self.keys_down
        speed = 3.05 if sprint else 2.15
        target_vx, target_vz = desired_x*speed, desired_z*speed
        accel = 12.0 if magnitude else 9.5
        blend = min(1.0, accel*dt)
        self.velocity_x += (target_vx-self.velocity_x)*blend
        self.velocity_z += (target_vz-self.velocity_z)*blend
        moving = abs(self.velocity_x)+abs(self.velocity_z) > .12
        self.is_moving = moving
        if moving:
            self.walk_phase += dt*(10.0 if sprint else 7.0)

        nx = self.player_x + self.velocity_x*dt
        nz = self.player_z + self.velocity_z*dt
        if self._blocked(nx,self.player_z):
            self.velocity_x = 0.0
        else:
            self.player_x = nx
        if self._blocked(self.player_x,nz):
            self.velocity_z = 0.0
        else:
            self.player_z = nz
        self._update_nearby()
        self.update()

    def _blocked(self, x, z):
        r=.22
        if x < -self.ROOM_X+r or x > self.ROOM_X-r or z < .18 or z > self.ROOM_BACK-.25:
            return True
        x0,x1,z0,z1=self.DESK_BOUNDS
        # Circle/rectangle test keeps the player from clipping through the desk.
        cx=max(x0,min(x,x1)); cz=max(z0,min(z,z1))
        return (x-cx)**2+(z-cz)**2 < r*r

    def _update_nearby(self):
        objects = {
            "laptop": (-.02, 2.83),
            "phone": (1.06, 2.78),
            "board": (1.15, 5.62),
        }
        nearest = min(objects, key=lambda name: (self.player_x-objects[name][0])**2+(self.player_z-objects[name][1])**2)
        distance = sqrt((self.player_x-objects[nearest][0])**2+(self.player_z-objects[nearest][1])**2)
        # A little wider than an arm's length so interactions don't feel fiddly.
        self.nearby = nearest if distance < (1.55 if nearest != "board" else 1.65) else None

    def _interact(self):
        self._update_nearby()
        if self.nearby and not self.transition_target:
            self.transition_target = self.nearby
            self.transition_elapsed = 0.0
            self.instruction = f"Approaching {self.nearby}..."
            self.velocity_x = self.velocity_z = 0.0
            self.keys_down.clear()
        elif not self.nearby:
            self.instruction = "Move within reach of an object, then press E."
        self.update()

    def keyPressEvent(self, event):
        key=event.key()
        if key == Qt.Key.Key_E or key in (Qt.Key.Key_Return,Qt.Key.Key_Enter):
            self._interact(); event.accept(); return
        if key == Qt.Key.Key_Escape:
            self._release_mouse(); event.accept(); return
        if key in (Qt.Key.Key_W,Qt.Key.Key_A,Qt.Key.Key_S,Qt.Key.Key_D,Qt.Key.Key_Up,Qt.Key.Key_Down,Qt.Key.Key_Left,Qt.Key.Key_Right,Qt.Key.Key_Shift):
            self.keys_down.add(key); event.accept(); return
        super().keyPressEvent(event)

    def keyReleaseEvent(self,event):
        self.keys_down.discard(event.key())
        super().keyReleaseEvent(event)

    def mousePressEvent(self,event):
        if event.button()==Qt.MouseButton.LeftButton and not self.mouse_captured:
            self._capture_mouse(); event.accept(); return
        super().mousePressEvent(event)

    def _capture_mouse(self):
        self.mouse_captured=True
        self.setCursor(QCursor(Qt.CursorShape.BlankCursor))
        self.setFocus()
        self._warp_to_center()
        self.instruction="MOUSE LOOK ACTIVE   ·   WASD MOVE   ·   SHIFT SPRINT   ·   E INTERACT   ·   ESC RELEASE"

    def _release_mouse(self):
        if not self.mouse_captured:
            return
        self.mouse_captured=False
        self.unsetCursor()
        self.keys_down.clear()
        self.velocity_x=self.velocity_z=0.0
        self.instruction="CLICK TO LOOK   ·   WASD TO MOVE   ·   E TO INTERACT"
        self.update()

    def _warp_to_center(self):
        self._warping_mouse=True
        QCursor.setPos(self.mapToGlobal(self.rect().center()))
        self._warping_mouse=False

    def mouseMoveEvent(self,event):
        if self.mouse_captured and not self._warping_mouse:
            center=self.mapToGlobal(self.rect().center())
            pos=event.globalPosition().toPoint()
            dx=pos.x()-center.x(); dy=pos.y()-center.y()
            if abs(dx)+abs(dy)>0:
                self.yaw = (self.yaw + dx*.0028) % (2*pi)
                self.pitch = max(-.34,min(.27,self.pitch-dy*.0024))
                self._warp_to_center()
                self.update()
        super().mouseMoveEvent(event)

    def focusOutEvent(self,event):
        self.keys_down.clear()
        self.velocity_x=self.velocity_z=0.0
        self._release_mouse()
        super().focusOutEvent(event)

    # ---------- HUD and final composite ----------
    def _draw_hud(self,p:QPainter):
        w,h=self.width(),self.height()
        # Dark transparent strip gives status text separation without hiding the room.
        p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor(9,12,12,155)); p.drawRoundedRect(QRectF(16,15,min(560,w*.53),46),9,9)
        p.setPen(QColor("#d8c7a8")); p.setFont(QFont("Segoe UI",9,QFont.Weight.Bold))
        p.drawText(30,33,self.career_status[:74].upper())
        p.setPen(QColor("#a6957d")); p.setFont(QFont("Segoe UI",8))
        p.drawText(30,49,"TOUCHLINE  /  HOME OFFICE")

        # Crosshair is subtle and only appears while mouse-look is captured.
        if self.mouse_captured:
            cx,cy=w*.5,h*.475
            p.setPen(QPen(QColor(221,213,190,125),1.0))
            p.drawLine(QPointF(cx-4,cy),QPointF(cx+4,cy)); p.drawLine(QPointF(cx,cy-4),QPointF(cx,cy+4))

        # Interaction card is compact and anchored low like an immersive game prompt.
        if self.transition_target:
            p.setPen(QColor("#e2d2b3")); p.setFont(QFont("Segoe UI",10,QFont.Weight.Bold))
            p.drawText(QRectF(0,h*.80,w,26),Qt.AlignmentFlag.AlignCenter,f"OPENING {self.transition_target.upper()}…")
        elif self.nearby:
            prompts={"laptop":"E   ·   USE LAPTOP","phone":"E   ·   ANSWER / USE PHONE","board":"E   ·   INSPECT CAREER BOARD"}
            text=prompts[self.nearby]
            p.setFont(QFont("Segoe UI",10,QFont.Weight.Bold))
            width=p.fontMetrics().horizontalAdvance(text)+34
            box=QRectF((w-width)/2,h-91,width,42)
            p.setPen(QPen(QColor("#9d8058"),1)); p.setBrush(QColor(17,19,17,228)); p.drawRoundedRect(box,7,7)
            p.setPen(QColor("#e2d2b3")); p.setFont(QFont("Segoe UI",10,QFont.Weight.Bold)); p.drawText(box,Qt.AlignmentFlag.AlignCenter,text)
        else:
            p.setPen(QColor(220,207,181,170)); p.setFont(QFont("Segoe UI",8))
            p.drawText(QRectF(16,h-38,w-32,20),Qt.AlignmentFlag.AlignLeft|Qt.AlignmentFlag.AlignVCenter,self.instruction)

        # Small vignette: warm center, darkened corners, minimal cost.
        vg=QRadialGradient(QPointF(w*.5,h*.48),max(w,h)*.72)
        vg.setColorAt(0,QColor(0,0,0,0)); vg.setColorAt(.62,QColor(0,0,0,12)); vg.setColorAt(1,QColor(0,0,0,135))
        p.setPen(Qt.PenStyle.NoPen); p.setBrush(QBrush(vg)); p.drawRect(self.rect())

    def paintEvent(self,event):
        p=QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing,True)
        p.setRenderHint(QPainter.RenderHint.TextAntialiasing,True)
        w,h=self.width(),self.height()

        # Soft atmospheric sky/ceiling gradient behind the modeled interior.
        sky=QLinearGradient(0,0,0,h)
        sky.setColorAt(0,QColor("#111716")); sky.setColorAt(.42,QColor("#29251f")); sky.setColorAt(1,QColor("#100e0c"))
        p.fillRect(self.rect(),sky)
        self._draw_room(p)
        self._draw_window(p)
        self._draw_room_objects(p)

        # Floating dust motes drift slowly in the lamp's warm beam.
        for i in range(19):
            x=-1.0 + ((i*.173 + self.anim_time*.018) % 2.0)
            z=2.1 + ((i*.219 + self.anim_time*.05) % 2.8)
            y=1.15 + .55*sin(self.anim_time*.45+i*1.7)
            q=self._project(x,y,z)
            if q:
                alpha=35+int(18*(.5+.5*sin(self.anim_time+i)))
                p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor(226,199,153,alpha)); p.drawEllipse(q[0],.8, .8)

        self._draw_hud(p)
        if self.transition_target:
            progress=min(1.0,self.transition_elapsed/self.transition_duration)
            shade=QColor(6,10,12,int(35+progress*105))
            p.fillRect(self.rect(),shade)
        p.end()


class OfficePage(QWidget):
    laptop_clicked=Signal()
    phone_clicked=Signal()
    board_clicked=Signal()

    def __init__(self,state):
        super().__init__()
        layout=QVBoxLayout(self)
        layout.setContentsMargins(0,0,0,0)
        layout.setSpacing(0)
        self.scene=OfficeScene()
        layout.addWidget(self.scene,1)
        self.scene.laptop_clicked.connect(self.laptop_clicked.emit)
        self.scene.phone_clicked.connect(self.phone_clicked.emit)
        self.scene.board_clicked.connect(self.board_clicked.emit)
        self.refresh_state(state)

    def refresh_state(self,state):
        role=state.current_job_title or "SEEKING A FIRST ROLE"
        club=state.current_club or "NO CLUB"
        self.scene.set_call_waiting(bool(state.pending_call_id))
        self.scene.set_career_status(f"{role}  /  {club}")
        self.scene.setFocus()

    def set_instruction(self,text,target=None):
        self.scene.set_instruction(text,target)

"""Small deterministic first-person collision helpers.

The controller uses a horizontal capsule approximation against AABBs.
Movement is swept in short substeps to avoid tunnelling, with a recovery
search if a camera transition or an old save leaves the player embedded.
"""
from __future__ import annotations

import math


# Collision layout for the procedural office in engine3d/scene.py.
# Bounds are measured from the room's inside wall faces; obstacle boxes are
# expanded slightly around furniture so the player capsule does not snag on
# thin decorative geometry. Keep this data centralised for testing.
OFFICE_ROOM_BOUNDS = (-5.10, 5.10, -5.10, 6.70)
OFFICE_OBSTACLES = (
    (-2.36, 2.36, -0.47, 1.98),   # desk top / apron / legs footprint
    (-0.64, 0.64, 1.91, 3.34),    # chair seat and back
    (4.54, 5.40, 1.18, 5.92),     # right-wall bookcase and shelves
    (-5.00, -4.56, -1.72, -0.28), # small trophy shelf on left wall
)


def office_collision_setup():
    """Return immutable room bounds and furniture collision rectangles."""
    return OFFICE_ROOM_BOUNDS, OFFICE_OBSTACLES


def circle_intersects_aabb(x: float, y: float, radius: float,
                           bounds: tuple[float, float, float, float]) -> bool:
    x0, x1, y0, y1 = bounds
    nearest_x = max(x0, min(x, x1))
    nearest_y = max(y0, min(y, y1))
    return (x - nearest_x) ** 2 + (y - nearest_y) ** 2 < radius ** 2


def can_occupy(x: float, y: float, radius: float,
               room: tuple[float, float, float, float],
               obstacles: tuple[tuple[float, float, float, float], ...]) -> bool:
    xmin, xmax, ymin, ymax = room
    if x - radius < xmin or x + radius > xmax or y - radius < ymin or y + radius > ymax:
        return False
    return not any(circle_intersects_aabb(x, y, radius, obstacle) for obstacle in obstacles)


def recover_position(x: float, y: float, radius: float,
                     room: tuple[float, float, float, float],
                     obstacles: tuple[tuple[float, float, float, float], ...],
                     max_distance: float = 2.0) -> tuple[float, float] | None:
    """Find the nearest free point around an embedded player position.

    This is a deterministic expanding-ring search. It prevents a bad spawn,
    resize or future furniture edit from permanently trapping the controller.
    """
    if can_occupy(x, y, radius, room, obstacles):
        return x, y
    step = max(.045, radius * .22)
    rings = int(max_distance / step)
    for ring in range(1, rings + 1):
        distance = ring * step
        samples = max(16, int(2 * math.pi * distance / step))
        candidates = []
        for i in range(samples):
            angle = 2 * math.pi * i / samples
            cx = x + math.cos(angle) * distance
            cy = y + math.sin(angle) * distance
            if can_occupy(cx, cy, radius, room, obstacles):
                candidates.append((cx, cy))
        if candidates:
            return min(candidates, key=lambda point: (point[0]-x)**2 + (point[1]-y)**2)
    return None


def slide_move(x: float, y: float, dx: float, dy: float, radius: float,
               room: tuple[float, float, float, float],
               obstacles: tuple[tuple[float, float, float, float], ...]) -> tuple[float, float, bool, bool]:
    """Sweep movement in short axis-separated steps and slide along obstacles."""
    recovered = recover_position(x, y, radius, room, obstacles)
    if recovered is not None:
        x, y = recovered

    max_step = max(.07, radius * .38)
    steps = max(1, int(math.ceil(max(abs(dx), abs(dy)) / max_step)))
    step_x, step_y = dx / steps, dy / steps
    blocked_x = blocked_y = False
    for _ in range(steps):
        next_x = x + step_x
        if can_occupy(next_x, y, radius, room, obstacles):
            x = next_x
        elif abs(step_x) > 1e-9:
            blocked_x = True

        next_y = y + step_y
        if can_occupy(x, next_y, radius, room, obstacles):
            y = next_y
        elif abs(step_y) > 1e-9:
            blocked_y = True
    return x, y, blocked_x, blocked_y

import unittest

from football_manager.engine3d.physics import (
    OFFICE_OBSTACLES, OFFICE_ROOM_BOUNDS, can_occupy, circle_intersects_aabb,
    office_collision_setup, recover_position, slide_move,
)


class FirstPersonPhysicsTests(unittest.TestCase):
    ROOM = (-5.0, 5.0, -5.0, 6.5)
    OBSTACLES = ((-2.3, 2.3, -.4, 1.9),)
    RADIUS = .29

    def test_room_boundary_blocks_player_capsule(self):
        self.assertFalse(can_occupy(4.9, 0, self.RADIUS, self.ROOM, self.OBSTACLES))
        self.assertTrue(can_occupy(4.5, 0, self.RADIUS, self.ROOM, self.OBSTACLES))

    def test_desk_blocks_player_capsule(self):
        self.assertTrue(circle_intersects_aabb(0, .5, self.RADIUS, self.OBSTACLES[0]))
        self.assertFalse(can_occupy(0, .5, self.RADIUS, self.ROOM, self.OBSTACLES))
        self.assertTrue(can_occupy(0, -1.0, self.RADIUS, self.ROOM, self.OBSTACLES))

    def test_axis_separation_slides_along_desk_edge(self):
        x, y, blocked_x, blocked_y = slide_move(
            2.6, -0.5, -.5, .8, self.RADIUS, self.ROOM, self.OBSTACLES
        )
        self.assertTrue(blocked_x)
        self.assertFalse(blocked_y)
        self.assertAlmostEqual(x, 2.6, places=2)
        self.assertAlmostEqual(y, .3, places=2)

    def test_large_delta_cannot_tunnel_through_desk(self):
        x, y, _, _ = slide_move(
            3.5, 0.0, -3.0, 0.0, self.RADIUS, self.ROOM, self.OBSTACLES
        )
        self.assertTrue(can_occupy(x, y, self.RADIUS, self.ROOM, self.OBSTACLES))
        self.assertGreaterEqual(x, 2.59)

    def test_embedded_player_is_recovered_to_nearest_free_space(self):
        recovered = recover_position(0.0, 0.0, self.RADIUS, self.ROOM, self.OBSTACLES)
        self.assertIsNotNone(recovered)
        self.assertTrue(can_occupy(*recovered, self.RADIUS, self.ROOM, self.OBSTACLES))

    def test_stuck_position_can_resume_moving(self):
        x, y, _, _ = slide_move(0.0, 0.0, 0.0, -0.5, self.RADIUS, self.ROOM, self.OBSTACLES)
        self.assertTrue(can_occupy(x, y, self.RADIUS, self.ROOM, self.OBSTACLES))

    def test_real_office_collision_setup_exists_and_returns_expected_geometry(self):
        room, obstacles = office_collision_setup()
        self.assertEqual(room, OFFICE_ROOM_BOUNDS)
        self.assertEqual(obstacles, OFFICE_OBSTACLES)
        self.assertGreaterEqual(len(obstacles), 3)

    def test_real_office_spawn_and_interaction_approaches_are_walkable(self):
        room, obstacles = office_collision_setup()
        # Initial spawn, front-of-desk laptop approach, and phone approach.
        for position in ((0.0, -4.35), (0.0, -0.78), (1.68, -0.78)):
            with self.subTest(position=position):
                self.assertTrue(can_occupy(*position, self.RADIUS, room, obstacles))

    def test_real_office_desk_and_room_edges_block_player(self):
        room, obstacles = office_collision_setup()
        self.assertFalse(can_occupy(0.0, 0.5, self.RADIUS, room, obstacles))
        self.assertFalse(can_occupy(4.95, -4.0, self.RADIUS, room, obstacles))


if __name__ == "__main__":
    unittest.main()

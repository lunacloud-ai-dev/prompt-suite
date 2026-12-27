import os
import unittest
from unittest import mock

from luna_app_promptsuite_compact import config, ste


class EnvBypassParityTests(unittest.TestCase):
    """Every tool must read the same falsy/truthy spellings (see tools/_shared/envflag.py)."""

    def test_falsy_spellings_disable(self) -> None:
        for raw in ("0", "false", "OFF", " No "):
            with mock.patch.dict(os.environ, {"LUNA_APP_PROMPTSUITE_COMPACT": raw}):
                self.assertTrue(config.env_bypass(), raw)

    def test_other_values_do_not_disable(self) -> None:
        for raw in ("", "1", "true", "maybe"):
            with mock.patch.dict(os.environ, {"LUNA_APP_PROMPTSUITE_COMPACT": raw}):
                self.assertFalse(config.env_bypass(), raw)

    def test_child_bypass_env_covers_every_hook_tool(self) -> None:
        for name in ("LUNA_APP_PROMPTSUITE_COMPACT", "LUNA_APP_PROMPTSUITE_COMPACT_GUARD", "LUNA_APP_PROMPTSUITE_TELEMETRY", "LUNA_APP_PROMPTSUITE_ESTIMATE", "LUNA_APP_PROMPTSUITE_SHIELD"):
            self.assertEqual(ste.CHILD_BYPASS_ENV.get(name), "0", name)


if __name__ == "__main__":
    unittest.main()

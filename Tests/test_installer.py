import json
import unittest
from unittest.mock import patch

from Installer import install


PHONE = dict(name="Phone", identifier="A", available=True, modelCode="iPhone16,1")


@patch("builtins.input")
@patch.object(install, "run")
class DeviceSelectionTests(unittest.TestCase):
    def test_only_available_iphone(self, run, prompt):
        run.return_value = json.dumps([dict(PHONE, simulator=True, identifier="S"),
                                       dict(PHONE, available=False, identifier="B"),
                                       dict(PHONE, modelCode="iPad14,1"), PHONE])
        self.assertEqual(install.choose_device(), "A")
        prompt.assert_not_called()

    def test_multiple_phones(self, run, prompt):
        run.return_value = json.dumps([PHONE, dict(PHONE, identifier="B")])
        prompt.return_value = "2"
        self.assertEqual(install.choose_device(), "B")
        prompt.assert_called_once()

    def test_no_phone(self, run, prompt):
        run.return_value = "[]"
        with self.assertRaisesRegex(SystemExit, "Connect and unlock"):
            install.choose_device()
        prompt.assert_not_called()

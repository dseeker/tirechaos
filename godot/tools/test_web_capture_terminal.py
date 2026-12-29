"""Synthetic ordering tests for preserving capture RED while observing terminal."""
import unittest
from test_web_temporal_review import capture_then_terminal


class CaptureTerminal(unittest.TestCase):
    def test_valid_capture_returns_only_after_terminal(self):
        calls=[]
        result=capture_then_terminal(lambda:(calls.append("capture") or "witness"),
            lambda:calls.append("terminal"),lambda error:calls.append("unexpected"))
        self.assertEqual(result,"witness")
        self.assertEqual(calls,["capture","terminal"])

    def test_capture_red_continues_terminal_but_stays_red(self):
        calls=[]
        original=ValueError("strict exact capture mismatch")
        def capture():
            calls.append("capture")
            raise original
        def failure(error):
            self.assertIs(error,original)
            calls.append("record")
        def terminal():
            calls.append("terminal")
        with self.assertRaisesRegex(RuntimeError,"capture gate remains RED") as e:
            capture_then_terminal(capture,terminal,failure)
        self.assertIs(e.exception.__cause__,original)
        self.assertEqual(calls,["capture","record","terminal"])

    def test_terminal_failure_not_misreported_as_verified(self):
        capture_error=ValueError("capture red")
        terminal_error=TimeoutError("actual natural route not finished")
        calls=[]
        def capture():
            calls.append("capture")
            raise capture_error
        def terminal():
            calls.append("terminal")
            raise terminal_error
        with self.assertRaises(TimeoutError) as e:
            capture_then_terminal(capture,terminal,lambda error:calls.append("record"))
        self.assertIs(e.exception,terminal_error)
        self.assertIs(e.exception.__cause__,capture_error)
        self.assertEqual(calls,["capture","record","terminal"])
        with self.assertRaises(TimeoutError):
            capture_then_terminal(lambda:"witness",terminal,lambda error:self.fail("unexpected capture failure"))


if __name__=="__main__":
    unittest.main()

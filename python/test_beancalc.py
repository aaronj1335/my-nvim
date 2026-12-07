"""Tests for beancalc.py.

The first five cases are ported from vscode-aaronsbeancountutils'
src/test/suite/extension.test.ts. Run with:

    python3 -m unittest discover -s python -v
"""

import json
import os
import subprocess
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import beancalc  # noqa: E402
from beancalc import CalcError, calculate  # noqa: E402

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "beancalc.py")


class PortedFromExtension(unittest.TestCase):
    def test_calculate(self):
        self.assertEqual(calculate("0.1 + 0.2"), ("0.3", "0.1 + 0.2 = 0.3"))

    def test_with_trailing_result(self):
        self.assertEqual(calculate("0.1 + 0.2 = 0.4"), ("0.3", "0.1 + 0.2 = 0.3"))

    def test_with_leading_comment(self):
        self.assertEqual(calculate("; 1 + 2"), ("3", "; 1 + 2 = 3"))

    def test_with_leading_comment_and_trailing_result(self):
        self.assertEqual(calculate("; 1 + 2 = 2"), ("3", "; 1 + 2 = 3"))

    def test_amount_with_cost(self):
        line = "  Assets:Vanguard:IRA 10.673 VFIFXG {127.64 USD}"
        self.assertEqual(calculate(line), ("1362.30172", f"{line} ; = 1362.30172"))


class Precedence(unittest.TestCase):
    """Operator precedence and associativity of calculator.jison."""

    def result(self, expression):
        return calculate(expression)[0]

    def test_power_binds_tighter_than_multiply(self):
        self.assertEqual(self.result("2*3^2"), "18")

    def test_unary_minus_binds_tighter_than_power(self):
        self.assertEqual(self.result("-2^2"), "4")

    def test_power_is_left_associative(self):
        self.assertEqual(self.result("2^3^2"), "64")

    def test_negative_exponent(self):
        self.assertEqual(self.result("2^-2"), "0.25")

    def test_left_associative_subtraction_and_division(self):
        self.assertEqual(self.result("10 - 4 - 3"), "3")
        self.assertEqual(self.result("100 / 10 / 5"), "2")

    def test_parentheses(self):
        self.assertEqual(self.result("(1 + 2) * 3"), "9")
        self.assertEqual(self.result("-(1 + 2)"), "-3")
        self.assertEqual(self.result("2 * -3"), "-6")
        self.assertEqual(self.result("1 - -1"), "2")


class DecimalJsCompatibility(unittest.TestCase):
    def result(self, expression):
        return calculate(expression)[0]

    def test_division_rounds_to_20_significant_digits(self):
        self.assertEqual(self.result("1 / 3"), "0.33333333333333333333")
        self.assertEqual(self.result("2 / 3"), "0.66666666666666666667")

    def test_exact_decimal_division(self):
        self.assertEqual(self.result("1362.30172 / 10.673"), "127.64")

    def test_trailing_zeros_are_dropped(self):
        self.assertEqual(self.result("1.50 * 2"), "3")
        self.assertEqual(self.result("1.10 + 1"), "2.1")
        self.assertEqual(self.result("100 * 30"), "3000")

    def test_zero(self):
        self.assertEqual(self.result("1 - 1"), "0")
        self.assertEqual(self.result("-0"), "0")
        self.assertEqual(self.result("0^0"), "1")

    def test_exponential_notation_thresholds(self):
        self.assertEqual(self.result("10^20"), "100000000000000000000")
        self.assertEqual(self.result("10^21"), "1e+21")
        self.assertEqual(self.result("1 / 1000000"), "0.000001")
        self.assertEqual(self.result("1 / 10000000"), "1e-7")
        self.assertEqual(self.result("15 / 100000000"), "1.5e-7")

    def test_long_literal_is_not_rounded(self):
        # decimal.js keeps every digit of a literal; only arithmetic rounds.
        self.assertEqual(self.result("12345678901234567890.12345"), "12345678901234567890.12345")
        self.assertEqual(self.result("123456789012345678901234.5"), "1.234567890123456789012345e+23")
        self.assertEqual(self.result("12345678901234567890.12345 + 0"), "12345678901234567890")


class Lines(unittest.TestCase):
    def test_recalculating_a_posting(self):
        line = "  Assets:Vanguard:IRA 10.673 VFIFXG {127.64 USD} ; = 1"
        self.assertEqual(
            calculate(line),
            ("1362.30172", "  Assets:Vanguard:IRA 10.673 VFIFXG {127.64 USD} ; = 1362.30172"),
        )

    def test_indented_comment(self):
        self.assertEqual(calculate("    ; 100 * 30"), ("3000", "    ; 100 * 30 = 3000"))

    def test_negative_previous_result_is_replaced(self):
        self.assertEqual(calculate("1 - 2 = -5"), ("-1", "1 - 2 = -1"))

    def test_posting_without_cost_is_an_error(self):
        with self.assertRaises(CalcError):
            calculate("  Expenses:Food  12.50 USD")


class Errors(unittest.TestCase):
    def test_garbage(self):
        for line in ("", "hello", "1 +", "(1 + 2", "1 2", "2PI", "1,000", "1.2.3", "+1", "3!"):
            with self.subTest(line=line), self.assertRaises(CalcError):
                calculate(line)

    def test_division_by_zero(self):
        for line in ("1 / 0", "-1 / 0", "0 ^ -1", "2 * (3 / 0)"):
            with self.subTest(line=line), self.assertRaisesRegex(CalcError, "Infinity"):
                calculate(line)

    def test_infinity_in_between_behaves_like_decimal_js(self):
        self.assertEqual(calculate("1 / (1 / 0)")[0], "0")
        self.assertEqual(calculate("5 + 1 / (2 / 0)")[0], "5")

    def test_negative_base_fractional_exponent(self):
        with self.assertRaises(CalcError):
            calculate("(-8)^0.5")


class CommandLine(unittest.TestCase):
    def run_script(self, line):
        return subprocess.run(
            [sys.executable, SCRIPT],
            input=line,
            capture_output=True,
            text=True,
            check=False,
        )

    def test_prints_json(self):
        proc = self.run_script("; 0.1 + 0.2\n")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(json.loads(proc.stdout), {"line": "; 0.1 + 0.2 = 0.3", "result": "0.3"})

    def test_non_zero_exit_on_garbage(self):
        proc = self.run_script("not math\n")
        self.assertNotEqual(proc.returncode, 0)
        self.assertEqual(proc.stdout, "")
        self.assertIn("beancalc:", proc.stderr)

    def test_module_has_no_third_party_imports(self):
        allowed = {"decimal", "json", "re", "sys"}
        imported = {name.split(".")[0] for name in beancalc.__dict__ if name in allowed}
        self.assertEqual(imported, allowed)


if __name__ == "__main__":
    unittest.main()

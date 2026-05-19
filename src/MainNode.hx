/**
 * MainNode.hx
 * Точка входа для JavaScript (Node.js) target.
 * Тот же вычислительный код что и Main.hx (C++ target),
 * но вместо Sys.println использует js.Lib.print.
 *
 * Компилируется: haxe build-node.hxml
 * Запуск:        node web/interpolation_node.js
 */

import DataLoader;
import DifferenceTable;
import Lagrange;
import Newton;
import Stirling;
import Bessel;
import InterpolationAnalyzer;
import TestRunner;
import PolynomialMacro;

class MainNode {

    static function print(s: String) {
        untyped __js__("process.stdout.write")(s + "\n");
    }

    static function main() {
        print("╔══════════════════════════════════════════════════════════════╗");
        print("║        ИНТЕРПОЛЯЦИЯ ФУНКЦИИ            ║");
        print("║        Node.js версия (Haxe → JS)                   ║");
        print("╚══════════════════════════════════════════════════════════════╝\n");

        // ── Пример из лекции (равноотстоящие узлы)
        var xsArr = [0.1, 0.2, 0.3, 0.4, 0.5];
        var ysArr = [1.25, 2.38, 3.79, 5.44, 7.14];
        var pts = DataLoader.fromArrays(xsArr, ysArr);
        var sorted = DataLoader.sortByX(pts);
        var h  = DataLoader.getStep(sorted);
        var fd = DifferenceTable.finiteDifferences(sorted);
        var dd = DifferenceTable.dividedDifferences(sorted);

        print(DifferenceTable.printFiniteDifferences(sorted, fd));
        print(DifferenceTable.printDividedDifferences(sorted, dd));

        var xTest = 0.35;
        print("=== РЕЗУЛЬТАТЫ при x* = " + xTest + " ===\n");
        printRow("Лагранж",           Lagrange.interpolate(sorted, xTest));
        printRow("Ньютон разд. (→)",  Newton.dividedForward(sorted, dd, xTest));
        printRow("Ньютон разд. (←)",  Newton.dividedBackward(sorted, dd, xTest));
        printRow("Ньютон кон. (→)",   Newton.finiteForward(sorted, fd, h, xTest));
        printRow("Ньютон кон. (←)",   Newton.finiteBackward(sorted, fd, h, xTest));
        printRow("Стирлинг",          Stirling.interpolate(sorted, fd, h, 2, xTest));
        printRow("Бессель",           Bessel.interpolate(sorted, fd, h, 2, xTest));

        // ── Генерация sin(x) ──────────────────────────────────────────────
        print("\n━━━━ ГЕНЕРАЦИЯ: sin(x) на [0,π], n=7, x*=0.7 ━━━━");
        var sinPts = DataLoader.sortByX(
            DataLoader.generate(SinX, 0, Math.PI, 7)
        );
        var sinExact = Math.sin(0.7);
        var sinLagr  = Lagrange.interpolate(sinPts, 0.7);
        print("sin(0.7) точное:  " + DifferenceTable.fmt(sinExact));
        print("Лагранж(0.7):     " + DifferenceTable.fmt(sinLagr));
        print("|Погрешность|:    " + DifferenceTable.fmt(Math.abs(sinLagr - sinExact)));

        // ── Macro демо ────────────────────────────────────────────────────
        print("\n━━━━ HAXE MACRO (compile-time генерация полинома) ━━━━");
        var poly = PolynomialMacro.buildNewton(
            [1.25, 22.6, -65.3, 214.941],
            [0.15, 0.2, 0.33]
        );
        print("N_3(0.22) через macro = " + DifferenceTable.fmt(poly(0.22)));
        print("Ожидается:    2.70748");

        // ── Тесты ─────────────────────────────────────────────────────────
        print("\n━━━━ АВТОМАТИЧЕСКИЕ ТЕСТЫ ━━━━");
        print(TestRunner.runAll());

        // ── Анализ ────────────────────────────────────────────────────────
        print("\n━━━━ АНАЛИЗ (sin(x), x*=0.7) ━━━━");
        var report = InterpolationAnalyzer.analyze(sinPts, 0.7, sinExact);
        print(InterpolationAnalyzer.printReport(report));
    }

    static function printRow(name: String, val: Float) {
        print(StringTools.rpad(name, " ", 22) + "= " + DifferenceTable.fmt(val));
    }
}

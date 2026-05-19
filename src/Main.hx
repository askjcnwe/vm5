import DataLoader;
import DifferenceTable;
import Lagrange;
import Newton;
import Stirling;
import Bessel;
import InterpolationAnalyzer;
import TestRunner;
import PolynomialMacro;

class Main {

    static function safeReadLine(defaultValue: String): String {
        var stdin = Sys.stdin();
        if (stdin == null) {
            Sys.println(" (stdin недоступен, используется значение по умолчанию: " + defaultValue + ")");
            return defaultValue;
        }
        try {
            var line = stdin.readLine();
            if (line == null) {
                Sys.println(" (EOF, используется значение по умолчанию: " + defaultValue + ")");
                return defaultValue;
            }
            return StringTools.trim(line);
        } catch (e: Dynamic) {
            // Если ввод недоступен (например, EOF в Docker), возвращаем значение по умолчанию
            Sys.println(" (ошибка ввода, используется значение по умолчанию: " + defaultValue + ")");
            return defaultValue;
        }
    }

    static function main() {
        println("╔══════════════════════════════════════════════════════════════╗");
        println("║          ИНТЕРПОЛЯЦИЯ ФУНКЦИИ — Лабораторная работа         ║");
        println("╚══════════════════════════════════════════════════════════════╝");
        println("");

        var points: Array<DataPoint> = null;
        var funcForExact: Null<GeneratorFunction> = null;

        println("Способ задания исходных данных:");
        println("  1 — ввод таблицы (x, y) с клавиатуры");
        println("  2 — загрузка из файла");
        println("  3 — генерация по функции");
        Sys.print("Ваш выбор (1/2/3): ");
        var choice = safeReadLine("3");

        switch (choice) {
            case "1": points = inputManual();
            case "2": points = inputFile();
            case "3":
                var r = inputGenerate();
                points = r.points;
                funcForExact = r.func;
            default:
                println("Используется пример по умолчанию.");
                points = DataLoader.fromArrays(
                    [0.1, 0.2, 0.3, 0.4, 0.5],
                    [1.25, 2.38, 3.79, 5.44, 7.14]
                );
        }

        if (points == null || points.length < 2) {
            println("Ошибка: не удалось загрузить данные.");
            return;
        }

        var sorted = DataLoader.sortByX(points);
        println("");
        println("Загружено " + sorted.length + " точек.");
        Sys.print("Введите точку интерполяции x*: ");
        var xTest = Std.parseFloat(safeReadLine(""));
        if (Math.isNaN(xTest)) {
            xTest = (sorted[0].x + sorted[sorted.length - 1].x) / 2.0;
            println("Используется середина интервала: x* = " + fmt(xTest));
        }

        runAll(sorted, xTest, funcForExact);

        println("");
        sep("АВТОМАТИЧЕСКИЕ ТЕСТЫ");
        println(TestRunner.runAll());

        sep("HAXE COMPILE-TIME MACRO");
        runMacroDemo();
    }

    // ── Способ 1: ручной ввод ────────────────────────────────────────
    static function inputManual(): Array<DataPoint> {
        println("");
        println("── Ввод таблицы с клавиатуры ──");
        Sys.print("Количество точек n: ");
        var n = Std.parseInt(safeReadLine(""));
        if (n == null || n < 2) { println("Ошибка: нужно не менее 2 точек."); return null; }
        var xs: Array<Float> = [];
        var ys: Array<Float> = [];
        for (i in 0...n) {
            Sys.print("  x[" + i + "] = ");
            xs.push(Std.parseFloat(safeReadLine("0")));
            Sys.print("  y[" + i + "] = ");
            ys.push(Std.parseFloat(safeReadLine("0")));
        }
        try { return DataLoader.fromArrays(xs, ys); }
        catch (e: String) { println("Ошибка: " + e); return null; }
    }

    // ── Способ 2: загрузка из файла ──────────────────────────────────
    static function inputFile(): Array<DataPoint> {
        println("");
        println("── Загрузка из файла ──");
        println("Тестовые файлы:");
        println("  test_data/test1_lecture.txt  — равноотстоящие узлы (h=0.1)");
        println("  test_data/test2_sqrt.txt     — y=sqrt(x), неравноотстоящие");
        println("  test_data/test3_nonequal.txt — неравноотстоящие узлы");
        Sys.print("Путь к файлу: ");
        var path = safeReadLine("test_data/test1_lecture.txt");
        try {
            var pts = DataLoader.fromString(sys.io.File.getContent(path));
            println("Загружено точек: " + pts.length);
            return pts;
        } catch (e: String) {
            println("Ошибка данных: " + e); return null;
        } catch (e: Dynamic) {
            println("Ошибка файла: " + Std.string(e)); return null;
        }
    }

    // ── Способ 3: генерация по функции ───────────────────────────────
    static function inputGenerate(): { points: Array<DataPoint>, func: GeneratorFunction } {
        println("");
        println("── Генерация по функции ──");
        println("  1 — sin(x)  2 — cos(x)  3 — exp(x)  4 — x²");
        Sys.print("Выберите функцию (1-4): ");
        var fIdx = Std.parseInt(safeReadLine("1"));
        var func = switch(fIdx) {
            case 2: GeneratorFunction.CosX;
            case 3: GeneratorFunction.ExpX;
            case 4: GeneratorFunction.X2;
            default: GeneratorFunction.SinX;
        };
        println("Функция: " + DataLoader.funcName(func));
        Sys.print("Левый конец a: ");
        var a = Std.parseFloat(safeReadLine("0"));
        Sys.print("Правый конец b: ");
        var b = Std.parseFloat(safeReadLine("1"));
        Sys.print("Количество точек n: ");
        var n = Std.parseInt(safeReadLine("5"));
        try {
            var pts = DataLoader.generate(func, a, b, n);
            println("Сгенерировано точек: " + pts.length);
            return { points: pts, func: func };
        } catch (e: String) {
            println("Ошибка: " + e);
            return { points: null, func: func };
        }
    }

    // ── Основные вычисления ──────────────────────────────────────────
    static function runAll(sorted: Array<DataPoint>, xTest: Float, ?func: GeneratorFunction) {
        var n = sorted.length;
        var isEq = DataLoader.isEquallySpaced(sorted);
        var h = isEq ? DataLoader.getStep(sorted) : 0.0;
        var dd = DifferenceTable.dividedDifferences(sorted);
        var fd = isEq ? DifferenceTable.finiteDifferences(sorted) : null;
        var exact: Null<Float> = (func != null) ? DataLoader.evalFunc(func, xTest) : null;

        sep("ИСХОДНЫЕ ДАННЫЕ");
        println("  " + StringTools.rpad("i", " ", 4)
            + StringTools.rpad("x_i", " ", 14)
            + "y_i");
        println("  " + StringTools.rpad("", "─", 30));
        for (i in 0...n)
            println("  " + StringTools.rpad("" + i, " ", 4)
                + StringTools.rpad(fmt(sorted[i].x), " ", 14)
                + fmt(sorted[i].y));
        println("");
        println("  Точка интерполяции: x* = " + fmt(xTest));
        println("  Узлы " + (isEq ? "равноотстоящие, h = " + fmt(h) : "неравноотстоящие"));

        sep("ТАБЛИЦА РАЗДЕЛЁННЫХ РАЗНОСТЕЙ");
        println(DifferenceTable.printDividedDifferences(sorted, dd));

        if (fd != null) {
            sep("ТАБЛИЦА КОНЕЧНЫХ РАЗНОСТЕЙ");
            println(DifferenceTable.printFiniteDifferences(sorted, fd));
        }

        sep("РЕЗУЛЬТАТЫ ИНТЕРПОЛЯЦИИ  x* = " + fmt(xTest));
        if (exact != null)
            println("  Точное значение " + DataLoader.funcName(func)
                + "(" + fmt(xTest) + ") = " + fmt(exact) + "\n");

        var W1 = 22; var W2 = 14;
        println(StringTools.rpad("  Метод", " ", W1 + 2)
            + StringTools.rpad("Значение", " ", W2)
            + (exact != null ? "|Погрешность|" : ""));
        println("  " + StringTools.rpad("", "─", W1 + W2 + (exact != null ? 14 : 0)));

        function row(name: String, val: Float) {
            var s = "  " + StringTools.rpad(name, " ", W1)
                + StringTools.rpad(fmt(val), " ", W2);
            if (exact != null) s += fmt(Math.abs(val - exact));
            println(s);
        }

        row("Лагранж", Lagrange.interpolate(sorted, xTest));
        row("Ньютон разд. (→)", Newton.dividedForward(sorted, dd, xTest));
        row("Ньютон разд. (←)", Newton.dividedBackward(sorted, dd, xTest));

        if (fd != null) {
            row("Ньютон кон. (→)", Newton.finiteForward(sorted, fd, h, xTest));
            row("Ньютон кон. (←)", Newton.finiteBackward(sorted, fd, h, xTest));

            var ci = Std.int(n / 2);
            var liB = Std.int(Math.max(0, ci - 1));
            var stirlVal = Stirling.interpolate(sorted, fd, h, ci, xTest);
            var bessVal  = Bessel.interpolate(sorted, fd, h, liB, xTest);
            row("Стирлинг", stirlVal);
            row("Бессель",  bessVal);

            println("");
            println("  Оценки погрешности Ньютона:");
            println("    Ньютон (→): R ≤ " + fmt(Newton.errorForward(fd, h, sorted, xTest)));
            println("    Ньютон (←): R ≤ " + fmt(Newton.errorBackward(fd, h, sorted, xTest)));

            sep("ФОРМУЛА СТИРЛИНГА");
            printStirlingDetail(sorted, fd, h, ci, xTest, stirlVal);

            sep("ФОРМУЛА БЕССЕЛЯ");
            printBesselDetail(sorted, fd, h, liB, xTest, bessVal);
        }

        sep("АНАЛИЗ РЕЗУЛЬТАТОВ");
        var report = InterpolationAnalyzer.analyze(sorted, xTest,
            exact != null ? exact : Math.NaN);
        println(InterpolationAnalyzer.printReport(report));

        if (func != null) {
            sep("ПОГРЕШНОСТИ В НЕСКОЛЬКИХ ТОЧКАХ");
            var xMin = sorted[0].x; var xMax = sorted[n - 1].x;
            var testXs: Array<Float> = [];
            for (i in 1...9) testXs.push(xMin + i * (xMax - xMin) / 9.0);
            println(InterpolationAnalyzer.compareAtMultiplePoints(
                sorted, testXs, DataLoader.evalFunc.bind(func)));
        }
    }

    // ── Стирлинг подробно ────────────────────────────────────────────
    // Формула: P(x) = y_0 + t*(Δy_{-1}+Δy_0)/2 + t²/2*Δ²y_{-1}
    //              + t(t²-1)/3!*(Δ³y_{-2}+Δ³y_{-1})/2
    //              + t²(t²-1)/4!*Δ⁴y_{-2} + ...
    static function printStirlingDetail(
        pts: Array<DataPoint>, fd: Array<Array<Float>>,
        h: Float, ci: Int, x: Float, result: Float
    ) {
        var t = (x - pts[ci].x) / h;
        var n = pts.length;
        var m = Std.int(Math.min(ci, n - 1 - ci));
        function g(off: Int, ord: Int): Float {
            var i = ci + off;
            return (i < 0 || i >= n || ord >= n - i) ? 0.0 : fd[i][ord];
        }
        println("  Центральный узел x_0 = " + fmt(pts[ci].x));
        println("  t = (" + fmt(x) + " - " + fmt(pts[ci].x) + ") / " + fmt(h) + " = " + fmt(t));
        println("  Применима при |t| ≤ 0.25: |t| = " + fmt(Math.abs(t))
            + (Math.abs(t) <= 0.25 ? "  ✓" : "  ⚠"));
        println("");
        println("  Вычисление по членам:");
        println("    y_0 = " + fmt(g(0, 0)));
        if (m >= 1) {
            var avg1 = (g(-1,1)+g(0,1))/2.0;
            println("    t*(Δy_{-1}+Δy_0)/2   = " + fmt(t) + " * " + fmt(avg1) + " = " + fmt(t*avg1));
            println("    t²/2 * Δ²y_{-1}       = " + fmt(t*t/2.0) + " * " + fmt(g(-1,2)) + " = " + fmt(t*t/2.0*g(-1,2)));
        }
        if (m >= 2) {
            var c3 = t*(t*t-1.0)/6.0;
            var avg3 = (g(-2,3)+g(-1,3))/2.0;
            println("    t(t²-1)/3!*(Δ³y_{-2}+Δ³y_{-1})/2 = " + fmt(c3) + " * " + fmt(avg3) + " = " + fmt(c3*avg3));
            var c4 = t*t*(t*t-1.0)/24.0;
            println("    t²(t²-1)/4! * Δ⁴y_{-2}            = " + fmt(c4) + " * " + fmt(g(-2,4)) + " = " + fmt(c4*g(-2,4)));
        }
        println("  ──────────────────────");
        println("  P(" + fmt(x) + ") = " + fmt(result));
    }

    // ── Бессель подробно ─────────────────────────────────────────────
    // Формула: P(x) = (y_0+y_1)/2 + (t-1/2)*Δy_0
    //              + t(t-1)/2!*(Δ²y_{-1}+Δ²y_0)/2
    //              + (t-1/2)*t(t-1)/3!*Δ³y_{-1}
    //              + t(t-1)(t+1)(t-2)/4!*(Δ⁴y_{-2}+Δ⁴y_{-1})/2 + ...
    static function printBesselDetail(
        pts: Array<DataPoint>, fd: Array<Array<Float>>,
        h: Float, li: Int, x: Float, result: Float
    ) {
        var t = (x - pts[li].x) / h;
        var n = pts.length;
        var mL = li; var mR = n - 2 - li;
        var m = Std.int(Math.min(mL, mR));
        function g(off: Int, ord: Int): Float {
            var i = li + off;
            return (i < 0 || i >= n || ord >= n - i) ? 0.0 : fd[i][ord];
        }
        var li1 = Std.int(Math.min(li + 1, n - 1));
        println("  Центральный интервал: [" + fmt(pts[li].x) + ", " + fmt(pts[li1].x) + "]");
        println("  t = (" + fmt(x) + " - " + fmt(pts[li].x) + ") / " + fmt(h) + " = " + fmt(t));
        println("  Применима при 0.25 ≤ |t| ≤ 0.75: |t| = " + fmt(Math.abs(t))
            + (Math.abs(t) >= 0.25 && Math.abs(t) <= 0.75 ? "  ✓" : "  ⚠"));
        println("");
        println("  Вычисление по членам:");
        println("    (y_0+y_1)/2                  = (" + fmt(g(0,0)) + "+" + fmt(g(1,0)) + ")/2 = " + fmt((g(0,0)+g(1,0))/2.0));
        println("    (t-1/2)*Δy_0                 = " + fmt(t-0.5) + " * " + fmt(g(0,1)) + " = " + fmt((t-0.5)*g(0,1)));
        if (m >= 1) {
            var c2 = t*(t-1.0)/2.0;
            var avg2 = (g(-1,2)+g(0,2))/2.0;
            println("    t(t-1)/2!*(Δ²y_{-1}+Δ²y_0)/2 = " + fmt(c2) + " * " + fmt(avg2) + " = " + fmt(c2*avg2));
            var c3 = (t-0.5)*t*(t-1.0)/6.0;
            println("    (t-1/2)*t(t-1)/3!*Δ³y_{-1}    = " + fmt(c3) + " * " + fmt(g(-1,3)) + " = " + fmt(c3*g(-1,3)));
        }
        if (m >= 2) {
            var c4 = t*(t-1.0)*(t+1.0)*(t-2.0)/24.0;
            var avg4 = (g(-2,4)+g(-1,4))/2.0;
            println("    t(t-1)(t+1)(t-2)/4!*(Δ⁴y_{-2}+Δ⁴y_{-1})/2 = " + fmt(c4) + " * " + fmt(avg4) + " = " + fmt(c4*avg4));
        }
        println("  ──────────────────────");
        println("  P(" + fmt(x) + ") = " + fmt(result));
    }

    // ── Macro демо ───────────────────────────────────────────────────
    static function runMacroDemo() {
        println("");
        println("PolynomialMacro.buildNewton() генерирует функцию на этапе компиляции.");
        println("Коэффициенты встраиваются как константы — нет массивов и циклов.");
        println("");
        println("Пример: разделённые разности [1.25, 22.6, -65.3, 214.941],");
        println("        узлы [0.15, 0.2, 0.33]");
        println("Генерируется (форма Горнера):");
        println("  f(x) = 1.25 + (x-0.15)*(22.6 + (x-0.2)*(-65.3 + (x-0.33)*214.941))");
        println("");
        var poly = PolynomialMacro.buildNewton(
            [1.25, 22.6, -65.3, 214.941], [0.15, 0.2, 0.33]);
        println("N_3(0.22) = " + fmt(poly(0.22)) + "  (ожидается: 2.70748)");
        var polyFin = PolynomialMacro.buildNewtonFinite(
            1.25, [1.13, 0.28, -0.04, -0.15], 0.1, 0.1);
        println("N_4(0.15) = " + fmt(polyFin(0.15)) + "  (ожидается: 1.78336)");
    }

    static function sep(title: String) {
        println("");
        println("══════════════════════════════════════════════════════════════");
        println(title);
        println("══════════════════════════════════════════════════════════════");
    }
    static function println(s: String) Sys.println(s);
    static function fmt(v: Float) return DifferenceTable.fmt(v);
}

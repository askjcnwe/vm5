import DataLoader;
import DifferenceTable;
import Lagrange;
import Newton;
import Stirling;
import Bessel;

class TestRunner {

    static var passed = 0;
    static var failed = 0;
    static var total  = 0;

    public static function runAll(): String {
        passed = 0; failed = 0; total = 0;
        var sb = new StringBuf();

        sb.add("── Корректные наборы данных ──\n\n");
        sb.add(testEqualSpaced());
        sb.add(testNonEqual());
        sb.add(testNewtonFinite());
        sb.add(testCentralFormulas());
        sb.add(testSinGeneration());

        sb.add("\n── Некорректные данные ──\n\n");
        sb.add(testDuplicateX());
        sb.add(testTooFewPoints());
        sb.add(testBadFormat());
        sb.add(testBadInterval());
        sb.add(testDivByZero());

        sb.add("\nИтог: " + passed + "/" + total + " пройдено");
        if (failed > 0) sb.add("  |  Провалено: " + failed);
        sb.add("\n");
        return sb.toString();
    }

    static function check(name: String, ok: Bool, detail: String): String {
        total++;
        if (ok) { passed++; return "  [PASS] " + name + "\n"; }
        failed++;
        return "  [FAIL] " + name + "\n         " + detail + "\n";
    }

    static function near(a: Float, b: Float, eps: Float = 1e-4): Bool
        return Math.abs(a - b) < eps;

    // ── T1: таблица с равноотстоящими узлами, h=0.1 ─────────────────
    // Данные: x=[0.1..0.5], y=[1.25,2.38,3.79,5.44,7.14], x*=0.35
    // Ожидаемые конечные разности: Δy0=1.13, Δ²y0=0.28, Δ³y0=-0.04, Δ⁴y0=-0.15
    // Лагранж при x*=0.35 ≈ 4.59336
    static function testEqualSpaced(): String {
        var sb = new StringBuf();
        sb.add("T1: Равноотстоящие узлы (h=0.1), x*=0.35\n");
        var pts = DataLoader.fromArrays([0.1,0.2,0.3,0.4,0.5],[1.25,2.38,3.79,5.44,7.14]);
        var fd  = DifferenceTable.finiteDifferences(pts);
        sb.add(check("Δy₀ = 1.13",   near(fd[0][1],  1.13,  1e-5), "Получено " + fmt(fd[0][1])));
        sb.add(check("Δ²y₀ = 0.28",  near(fd[0][2],  0.28,  1e-5), "Получено " + fmt(fd[0][2])));
        sb.add(check("Δ³y₀ = -0.04", near(fd[0][3], -0.04,  1e-5), "Получено " + fmt(fd[0][3])));
        sb.add(check("Δ⁴y₀ = -0.15", near(fd[0][4], -0.15,  1e-5), "Получено " + fmt(fd[0][4])));
        var lagr = Lagrange.interpolate(pts, 0.35);
        sb.add(check("Лагранж(0.35) ≈ 4.59336", near(lagr, 4.59336, 1e-4), "Получено " + fmt(lagr)));
        // Теорема единственности: все методы совпадают
        var dd   = DifferenceTable.dividedDifferences(pts);
        var ndiv = Newton.dividedForward(pts, dd, 0.35);
        sb.add(check("Лагранж = Ньютон (единственность)", near(lagr, ndiv, 1e-8),
            "|Лагр - Ньютон| = " + fmt(Math.abs(lagr - ndiv))));
        return sb.toString();
    }

    // ── T2: неравноотстоящие узлы, x*=0.22 ──────────────────────────
    // Данные: x=[0.15,0.2,0.33,0.47], y=[1.25,2.38,3.79,5.44]
    // Разделённые разности: f(x0,x1)=22.6; f(x0,x1,x2)=-65.3; f(x0..x3)=214.941
    // N₃(0.22)→ = 2.70748, N₃(0.22)← = 2.70745
    static function testNonEqual(): String {
        var sb = new StringBuf();
        sb.add("T2: Неравноотстоящие узлы, x*=0.22\n");
        var pts = DataLoader.fromArrays([0.15,0.2,0.33,0.47],[1.25,2.38,3.79,5.44]);
        var dd  = DifferenceTable.dividedDifferences(pts);
        sb.add(check("f(x0,x1) = 22.6",     near(dd[0][1],  22.6,   0.05), "Получено " + fmt(dd[0][1])));
        sb.add(check("f(x0,x1,x2) = -65.3", near(dd[0][2], -65.3,   0.1),  "Получено " + fmt(dd[0][2])));
        sb.add(check("f(x0..x3) = 214.941", near(dd[0][3],  214.941, 0.1),  "Получено " + fmt(dd[0][3])));
        var fwd = Newton.dividedForward(pts, dd, 0.22);
        var bwd = Newton.dividedBackward(pts, dd, 0.22);
        sb.add(check("N₃(0.22)→ = 2.70748", near(fwd, 2.70748, 1e-3), "Получено " + fmt(fwd)));
        sb.add(check("N₃(0.22)← = 2.70745", near(bwd, 2.70745, 1e-3), "Получено " + fmt(bwd)));
        sb.add(check("Узлы — неравноотстоящие", !DataLoader.isEquallySpaced(pts), ""));
        return sb.toString();
    }

    // ── T3: Ньютон с конечными разностями ────────────────────────────
    // x*=0.15: t=(0.15-0.1)/0.1=0.5, N₄(0.15)→ = 1.78336
    // x*=0.47: t=(0.47-0.5)/0.1=-0.3, N₄(0.47)← = 6.64208
    static function testNewtonFinite(): String {
        var sb = new StringBuf();
        sb.add("T3: Ньютон с конечными разностями\n");
        var pts = DataLoader.fromArrays([0.1,0.2,0.3,0.4,0.5],[1.25,2.38,3.79,5.44,7.14]);
        var h   = DataLoader.getStep(pts);
        var fd  = DifferenceTable.finiteDifferences(pts);
        var t15 = (0.15 - pts[0].x) / h;
        sb.add(check("t(0.15) = 0.5", near(t15, 0.5, 1e-10), "Получено " + fmt(t15)));
        var n15 = Newton.finiteForward(pts, fd, h, 0.15);
        sb.add(check("N₄(0.15)→ = 1.78336", near(n15, 1.78336, 1e-4), "Получено " + fmt(n15)));
        var t47 = (0.47 - pts[4].x) / h;
        sb.add(check("t(0.47) = -0.3", near(t47, -0.3, 1e-10), "Получено " + fmt(t47)));
        var n47 = Newton.finiteBackward(pts, fd, h, 0.47);
        sb.add(check("N₄(0.47)← = 6.64208", near(n47, 6.64208, 1e-4), "Получено " + fmt(n47)));
        return sb.toString();
    }

    // ── T4: Стирлинг и Бессель ───────────────────────────────────────
    // Центр x0=0.3 (index 2), x*=0.32 → t=0.2
    // Стирлинг(0.32) = 4.10472
    // x*=0.28 → t=-0.2, Стирлинг(0.28) ≈ 3.48536
    static function testCentralFormulas(): String {
        var sb = new StringBuf();
        sb.add("T4: Стирлинг и Бессель\n");
        var pts = DataLoader.fromArrays([0.1,0.2,0.3,0.4,0.5],[1.25,2.38,3.79,5.44,7.14]);
        var h   = DataLoader.getStep(pts);
        var fd  = DifferenceTable.finiteDifferences(pts);
        var ci  = 2;
        var t32 = (0.32 - pts[ci].x) / h;
        sb.add(check("t(0.32) = 0.2", near(t32, 0.2, 1e-10), "Получено " + fmt(t32)));
        sb.add(check("|t|=0.2 ≤ 0.25 — Стирлинг применим", Math.abs(t32) <= 0.25, ""));
        var s32 = Stirling.interpolate(pts, fd, h, ci, 0.32);
        sb.add(check("Стирлинг(0.32) = 4.10472", near(s32, 4.10472, 1e-4), "Получено " + fmt(s32)));
        var s28 = Stirling.interpolate(pts, fd, h, ci, 0.28);
        sb.add(check("Стирлинг(0.28) ≈ 3.48536", near(s28, 3.48536, 1e-3), "Получено " + fmt(s28)));
        var t32b = (0.32 - pts[1].x) / h;
        sb.add(check("0.25≤|t_Бессель|≤0.75 при x*=0.32",
            Math.abs(t32b) >= 0.25 && Math.abs(t32b) <= 0.75, "|t|=" + fmt(Math.abs(t32b))));
        return sb.toString();
    }

    // ── T5: генерация по sin(x), n=7 ────────────────────────────────
    static function testSinGeneration(): String {
        var sb = new StringBuf();
        sb.add("T5: Генерация по sin(x), n=7, x*=0.7\n");
        var pts    = DataLoader.sortByX(DataLoader.generate(SinX, 0, Math.PI, 7));
        var exact  = Math.sin(0.7);
        var lagr   = Lagrange.interpolate(pts, 0.7);
        sb.add(check("Сгенерировано 7 точек", pts.length == 7, "Получено " + pts.length));
        sb.add(check("Первая точка: x=0, y=0",
            near(pts[0].x, 0, 1e-10) && near(pts[0].y, 0, 1e-10), ""));
        sb.add(check("Погрешность Лагранжа < 0.001", Math.abs(lagr - exact) < 0.001,
            "|ошибка| = " + fmt(Math.abs(lagr - exact))));
        var dd   = DifferenceTable.dividedDifferences(pts);
        var ndiv = Newton.dividedForward(pts, dd, 0.7);
        sb.add(check("Лагранж = Ньютон (единственность)", near(lagr, ndiv, 1e-8),
            "|разность| = " + fmt(Math.abs(lagr - ndiv))));
        var h  = DataLoader.getStep(pts);
        var fd = DifferenceTable.finiteDifferences(pts);
        var ci = Std.int(pts.length / 2);
        var stirl = Stirling.interpolate(pts, fd, h, ci, 0.7);
        var bess  = Bessel.interpolate(pts, fd, h, ci - 1, 0.7);
        var maxDev = Math.max(
            Math.max(Math.abs(lagr - ndiv), Math.abs(lagr - Newton.finiteForward(pts, fd, h, 0.7))),
            Math.max(Math.abs(lagr - stirl), Math.abs(lagr - bess))
        );
        sb.add(check("Все методы расходятся менее чем на 1e-3", maxDev < 1e-3,
            "Макс. разброс = " + fmt(maxDev)));
        return sb.toString();
    }

    // ── E1: повторяющиеся x ─────────────────────────────────────────
    static function testDuplicateX(): String {
        var sb = new StringBuf();
        sb.add("E1: Повторяющиеся x\n");
        var caught = false; var msg = "";
        try { DataLoader.fromArrays([1.0,2.0,2.0,3.0],[1.0,2.0,3.0,4.0]); }
        catch (e: String) { caught = true; msg = e; }
        sb.add(check("Выброшено исключение", caught, "Исключение не получено"));
        sb.add(check("Сообщение содержит описание ошибки",
            msg.toLowerCase().indexOf("повторяющ") >= 0 || msg.toLowerCase().indexOf("одинак") >= 0,
            "Сообщение: " + msg));
        return sb.toString();
    }

    // ── E2: мало точек ──────────────────────────────────────────────
    static function testTooFewPoints(): String {
        var sb = new StringBuf();
        sb.add("E2: Менее 2 точек\n");
        var c0 = false; try { DataLoader.fromArrays([], []); } catch (_: String) { c0 = true; }
        var c1 = false; try { DataLoader.fromArrays([1.0],[2.0]); } catch (_: String) { c1 = true; }
        sb.add(check("Ошибка при 0 точках", c0, ""));
        sb.add(check("Ошибка при 1 точке",  c1, ""));
        var c2 = true;
        try {
            var pts = DataLoader.fromArrays([0.0,1.0],[0.0,1.0]);
            c2 = near(Lagrange.interpolate(pts, 0.5), 0.5, 1e-10);
        } catch (_: String) { c2 = false; }
        sb.add(check("2 точки — линейная интерп. корректна", c2, "L1(0.5) должен быть 0.5"));
        return sb.toString();
    }

    // ── E3: плохой формат файла ──────────────────────────────────────
    static function testBadFormat(): String {
        var sb = new StringBuf();
        sb.add("E3: Некорректный формат\n");
        var c1 = false; try { DataLoader.fromString("1.0 abc\n2.0 4.0\n"); } catch (_: String) { c1 = true; }
        var c2 = false; try { DataLoader.fromString("1.0\n2.0\n3.0\n"); }    catch (_: String) { c2 = true; }
        var c3 = true;
        try {
            var pts = DataLoader.fromString("# comment\n1.0 2.0\n3.0 4.0\n5.0 6.0\n");
            c3 = pts.length == 3;
        } catch (_: String) { c3 = false; }
        var c4 = true;
        try {
            var pts = DataLoader.fromString("1.0,2.0\n3.0;4.0\n5.0\t6.0\n");
            c4 = pts.length == 3;
        } catch (_: String) { c4 = false; }
        sb.add(check("Ошибка при нечисловых данных", c1, ""));
        sb.add(check("Ошибка при одной колонке",     c2, ""));
        sb.add(check("Комментарии (#) игнорируются", c3, ""));
        sb.add(check("Разделители: запятая, ';', таб", c4, ""));
        return sb.toString();
    }

    // ── E4: некорректный интервал генерации ─────────────────────────
    static function testBadInterval(): String {
        var sb = new StringBuf();
        sb.add("E4: Некорректный интервал\n");
        var c1 = false; try { DataLoader.generate(SinX, 5.0, 1.0, 10); } catch (_: String) { c1 = true; }
        var c2 = false; try { DataLoader.generate(CosX, 1.0, 1.0, 10); } catch (_: String) { c2 = true; }
        var c3 = false; try { DataLoader.generate(ExpX, 0.0, 1.0, 1);  } catch (_: String) { c3 = true; }
        var c4 = true;
        try {
            var pts = DataLoader.generate(X2, -1.0, 1.0, 5);
            c4 = pts.length == 5 && near(pts[0].y, 1.0, 1e-10) && near(pts[2].y, 0.0, 1e-10);
        } catch (_: String) { c4 = false; }
        sb.add(check("Ошибка при a > b", c1, ""));
        sb.add(check("Ошибка при a = b", c2, ""));
        sb.add(check("Ошибка при n = 1", c3, ""));
        sb.add(check("x² на [-1,1]: y[0]=1, y[2]=0", c4, ""));
        return sb.toString();
    }

    // ── E5: потенциальное деление на ноль ────────────────────────────
    static function testDivByZero(): String {
        var sb = new StringBuf();
        sb.add("E5: Защита от деления на ноль\n");
        var c1 = false;
        try { DataLoader.fromArrays([1.0,1.0,2.0],[3.0,4.0,5.0]); }
        catch (_: String) { c1 = true; }
        sb.add(check("Валидация перехватывает x[0]=x[1]", c1, ""));
        var c2 = true;
        try {
            var pts = DataLoader.fromArrays([0.0, 1e-8, 1.0],[0.0, 1e-8, 1.0]);
            var dd  = DifferenceTable.dividedDifferences(pts);
            c2 = Math.isFinite(dd[0][1]);
        } catch (_: String) { c2 = false; }
        sb.add(check("Разности конечны при x близких, но различных", c2, ""));
        return sb.toString();
    }

    static function fmt(v: Float) return DifferenceTable.fmt(v);
}

import DataLoader;
import DifferenceTable;
import Lagrange;
import Newton;
import Stirling;
import Bessel;

typedef MethodResult = {
    var name:       String;
    var value:      Float;
    var applicable: Bool;
    var note:       String;
}

typedef AnalysisReport = {
    var xTest:          Float;
    var results:        Array<MethodResult>;
    var meanValue:      Float;
    var maxDeviation:   Float;
    var uniquenessCheck: Bool;
    var recommendation: String;
    var errorBounds:    String;
}

class InterpolationAnalyzer {

    public static function analyze(
        points:     Array<DataPoint>,
        xVal:       Float,
        exactValue: Null<Float> = null
    ): AnalysisReport {

        var sorted   = DataLoader.sortByX(points);
        var n        = sorted.length;
        var isEq     = DataLoader.isEquallySpaced(sorted);
        var h        = isEq ? DataLoader.getStep(sorted) : 0.0;
        var dd       = DifferenceTable.dividedDifferences(sorted);
        var fd       = isEq ? DifferenceTable.finiteDifferences(sorted) : null;
        var ci       = Std.int(n / 2);
        var liB      = Std.int(Math.max(0, ci - 1));
        var tStirl   = isEq ? (xVal - sorted[ci].x)  / h : Math.NaN;
        var tBess    = isEq ? (xVal - sorted[liB].x) / h : Math.NaN;
        var xMid     = (sorted[0].x + sorted[n - 1].x) / 2.0;

        var results: Array<MethodResult> = [];

        results.push({
            name: "Лагранж",
            value: Lagrange.interpolate(sorted, xVal),
            applicable: true,
            note: "Применим для любых узлов"
        });

        results.push({
            name: "Ньютон разд. (→)",
            value: Newton.dividedForward(sorted, dd, xVal),
            applicable: true,
            note: "Разделённые разности"
        });

        results.push({
            name: "Ньютон разд. (←)",
            value: Newton.dividedBackward(sorted, dd, xVal),
            applicable: true,
            note: "Разделённые разности"
        });

        if (isEq && fd != null) {
            var isLeft = xVal <= xMid;

            results.push({
                name: "Ньютон кон. (→)",
                value: Newton.finiteForward(sorted, fd, h, xVal),
                applicable: isLeft,
                note: isLeft ? "x* в левой половине — рекомендуется"
                             : "x* в правой половине → используйте (←)"
            });

            results.push({
                name: "Ньютон кон. (←)",
                value: Newton.finiteBackward(sorted, fd, h, xVal),
                applicable: !isLeft,
                note: !isLeft ? "x* в правой половине — рекомендуется"
                              : "x* в левой половине → используйте (→)"
            });

            var stirlOk = Math.abs(tStirl) <= 0.25;
            results.push({
                name: "Стирлинг",
                value: Stirling.interpolate(sorted, fd, h, ci, xVal),
                applicable: stirlOk,
                note: "|t| = " + DifferenceTable.fmt(Math.abs(tStirl))
                    + (stirlOk ? " ≤ 0.25 ✓" : " > 0.25 ⚠")
            });

            var bessOk = Math.abs(tBess) >= 0.25 && Math.abs(tBess) <= 0.75;
            results.push({
                name: "Бессель",
                value: Bessel.interpolate(sorted, fd, h, liB, xVal),
                applicable: bessOk,
                note: "|t| = " + DifferenceTable.fmt(Math.abs(tBess))
                    + (bessOk ? " ∈ [0.25, 0.75] ✓" : " вне [0.25, 0.75] ⚠")
            });
        }

        var values = results.map(r -> r.value).filter(Math.isFinite);
        var mean   = values.length > 0
            ? Lambda.fold(values, function(v, s) return s + v, 0.0) / values.length
            : Math.NaN;
        var maxDev = values.length > 0
            ? Lambda.fold(values, function(v, m) return Math.max(m, Math.abs(v - mean)), 0.0)
            : Math.NaN;

        return {
            xTest:           xVal,
            results:         results,
            meanValue:       mean,
            maxDeviation:    maxDev,
            uniquenessCheck: maxDev < 1e-6,
            recommendation:  buildRecommendation(isEq, tStirl, tBess, xVal, sorted),
            errorBounds:     buildErrorStr(sorted, fd, h, xVal, exactValue)
        };
    }

    static function buildErrorStr(
        sorted: Array<DataPoint>,
        fd:     Null<Array<Array<Float>>>,
        h:      Float,
        xVal:   Float,
        exact:  Null<Float>
    ): String {
        var sb = new StringBuf();
        var n  = sorted.length;

        if (exact != null && Math.isFinite(exact)) {
            var lagr = Lagrange.interpolate(sorted, xVal);
            sb.add("Фактическая погрешность: |P(x*) - f(x*)| = "
                + DifferenceTable.fmt(Math.abs(lagr - exact)) + "\n");
            sb.add("Точное значение: f(" + DifferenceTable.fmt(xVal)
                + ") = " + DifferenceTable.fmt(exact) + "\n\n");
        }

        // Теоретическая оценка: R_n ≤ M^{n+1}/(n+1)! * |(x-x0)···(x-xn)|
        var prod    = 1.0;
        for (p in sorted) prod *= Math.abs(xVal - p.x);
        var factNp1 = 1.0;
        for (k in 1...(n + 1)) factNp1 *= k;

        sb.add("Оценка погрешности Лагранжа:\n");
        sb.add("  R_n ≤ M/(n+1)! · |(x-x0)···(x-xn)|\n");
        sb.add("  |(x-x0)···(x-xn)| = " + DifferenceTable.fmt(prod) + "\n");
        sb.add("  При M=1 (sin/cos): R_n ≤ " + DifferenceTable.fmt(prod / factNp1) + "\n");

        if (fd != null && n >= 2) {
            sb.add("\nОценка через конечные разности:\n");
            sb.add("  Δ^" + (n-1) + " y0 = " + DifferenceTable.fmt(fd[0][n-1]) + "\n");
            sb.add("  R (Ньютон→) ≤ " + DifferenceTable.fmt(Newton.errorForward(fd, h, sorted, xVal)) + "\n");
            sb.add("  R (Ньютон←) ≤ " + DifferenceTable.fmt(Newton.errorBackward(fd, h, sorted, xVal)) + "\n");
        }
        return sb.toString();
    }

    static function buildRecommendation(
        isEq:   Bool,
        tS:     Float,
        tB:     Float,
        xVal:   Float,
        sorted: Array<DataPoint>
    ): String {
        if (!isEq) return
            "Узлы неравноотстоящие:\n" +
            "  Рекомендуется Ньютон с разделёнными разностями или Лагранж.\n" +
            "  Формулы Стирлинга и Бесселя не применяются.";

        var n    = sorted.length;
        var xMid = (sorted[0].x + sorted[n - 1].x) / 2.0;
        var sb   = new StringBuf();
        sb.add("Узлы равноотстоящие:\n");

        if (Math.abs(tS) <= 0.25)
            sb.add("  ★ Стирлинг   (|t|=" + DifferenceTable.fmt(Math.abs(tS)) + " ≤ 0.25)\n");
        else if (Math.abs(tB) >= 0.25 && Math.abs(tB) <= 0.75)
            sb.add("  ★ Бессель    (0.25 ≤ |t|=" + DifferenceTable.fmt(Math.abs(tB)) + " ≤ 0.75)\n");
        else if (xVal <= xMid)
            sb.add("  ★ Ньютон (→) (x* в левой половине)\n");
        else
            sb.add("  ★ Ньютон (←) (x* в правой половине)\n");

        sb.add("  Лагранж применим всегда, но при добавлении узла требует пересчёта.");
        return sb.toString();
    }

    public static function printReport(report: AnalysisReport): String {
        var sb  = new StringBuf();
        var sep = StringTools.rpad("", "─", 62);

        sb.add(sep + "\n");
        var W1 = 20; var W2 = 14; var W3 = 10;
        sb.add(StringTools.rpad("Метод", " ", W1)
            + StringTools.rpad("Значение", " ", W2)
            + StringTools.rpad("Статус", " ", W3)
            + "Примечание\n");
        sb.add(sep + "\n");

        for (r in report.results) {
            sb.add(StringTools.rpad(r.name, " ", W1)
                + StringTools.rpad(DifferenceTable.fmt(r.value), " ", W2)
                + StringTools.rpad(r.applicable ? "✓ OK" : "⚠", " ", W3)
                + r.note + "\n");
        }

        sb.add("\n");
        sb.add("Среднее:         " + DifferenceTable.fmt(report.meanValue) + "\n");
        sb.add("Макс. разброс:   " + DifferenceTable.fmt(report.maxDeviation) + "\n");
        sb.add("Единственность:  "
            + (report.uniquenessCheck
                ? "✓ все методы совпадают (разброс < 1e-6)"
                : "⚠ разброс > 1e-6 (проверьте применимость метода)") + "\n");
        sb.add("\n" + sep + "\n");
        sb.add(report.errorBounds);
        sb.add("\nРекомендация:\n" + report.recommendation + "\n");
        sb.add(sep + "\n");

        return sb.toString();
    }

    public static function compareAtMultiplePoints(
        points:   Array<DataPoint>,
        testXs:   Array<Float>,
        exactFn:  Float -> Float
    ): String {
        var sorted = DataLoader.sortByX(points);
        var isEq   = DataLoader.isEquallySpaced(sorted);
        var h      = isEq ? DataLoader.getStep(sorted) : 0.0;
        var dd     = DifferenceTable.dividedDifferences(sorted);
        var fd     = isEq ? DifferenceTable.finiteDifferences(sorted) : null;
        var n      = sorted.length;
        var ci     = Std.int(n / 2);
        var liB    = Std.int(Math.max(0, ci - 1));

        var sb = new StringBuf();
        var W  = 10;
        sb.add(StringTools.rpad("x*", " ", W)
            + StringTools.rpad("f(x*)", " ", W)
            + StringTools.rpad("|Лагр.|", " ", W)
            + StringTools.rpad("|НьютД→|", " ", W)
            + (fd != null ? StringTools.rpad("|НьютК→|", " ", W)
                          + StringTools.rpad("|Стирл.|", " ", W)
                          + StringTools.rpad("|Бессель|", " ", W) : "")
            + "\n");
        sb.add(StringTools.rpad("", "─", W * (fd != null ? 7 : 4)) + "\n");

        for (xv in testXs) {
            var ex   = exactFn(xv);
            var lagr = Math.abs(Lagrange.interpolate(sorted, xv) - ex);
            var ndiv = Math.abs(Newton.dividedForward(sorted, dd, xv) - ex);
            sb.add(StringTools.rpad(DifferenceTable.fmt(xv), " ", W)
                + StringTools.rpad(DifferenceTable.fmt(ex), " ", W)
                + StringTools.rpad(DifferenceTable.fmt(lagr), " ", W)
                + StringTools.rpad(DifferenceTable.fmt(ndiv), " ", W));
            if (fd != null) {
                var nfin  = Math.abs(Newton.finiteForward(sorted, fd, h, xv) - ex);
                var stirl = Math.abs(Stirling.interpolate(sorted, fd, h, ci, xv) - ex);
                var bess  = Math.abs(Bessel.interpolate(sorted, fd, h, liB, xv) - ex);
                sb.add(StringTools.rpad(DifferenceTable.fmt(nfin),  " ", W)
                    + StringTools.rpad(DifferenceTable.fmt(stirl), " ", W)
                    + StringTools.rpad(DifferenceTable.fmt(bess),  " ", W));
            }
            sb.add("\n");
        }
        sb.add("\nВсе методы дают одинаковый интерполяционный многочлен");
        sb.add(" — различия вызваны ошибками округления.\n");
        return sb.toString();
    }
}

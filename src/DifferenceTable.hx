import DataLoader;

class DifferenceTable {

    // Разделённые разности: dd[i][k] = f(x_i, ..., x_{i+k})
    // Нулевой порядок: dd[i][0] = y_i
    // k-й порядок: dd[i][k] = (dd[i+1][k-1] - dd[i][k-1]) / (x_{i+k} - x_i)
    public static function dividedDifferences(points: Array<DataPoint>): Array<Array<Float>> {
        var n = points.length;
        var dd: Array<Array<Float>> = [];
        for (i in 0...n) {
            dd.push([]);
            for (j in 0...n) dd[i].push(0.0);
        }
        for (i in 0...n)
            dd[i][0] = points[i].y;
        for (k in 1...n)
            for (i in 0...(n - k))
                dd[i][k] = (dd[i + 1][k - 1] - dd[i][k - 1]) / (points[i + k].x - points[i].x);
        return dd;
    }

    public static function printDividedDifferences(points: Array<DataPoint>, dd: Array<Array<Float>>): String {
        var n  = points.length;
        var sb = new StringBuf();
        var w  = 13;
        sb.add(padR("x_i", w));
        sb.add(padR("f(x_i)", w));
        for (k in 1...n) sb.add(padR('f[' + k + ']', w));
        sb.add("\n");
        sb.add(StringTools.rpad("", "-", w * (n + 1)) + "\n");
        for (i in 0...n) {
            sb.add(padR(fmt(points[i].x), w));
            for (k in 0...(n - i)) sb.add(padR(fmt(dd[i][k]), w));
            sb.add("\n");
        }
        sb.add("\nКоэффициенты Ньютона (→): ");
        for (k in 0...n) sb.add(fmt(dd[0][k]) + "  ");
        sb.add("\n");
        return sb.toString();
    }

    // Конечные разности: fd[i][k] = Δ^k y_i
    // Δy_i = y_{i+1} - y_i
    // Δ^k y_i = Δ^{k-1} y_{i+1} - Δ^{k-1} y_i
    public static function finiteDifferences(points: Array<DataPoint>): Array<Array<Float>> {
        var n = points.length;
        var fd: Array<Array<Float>> = [];
        for (i in 0...n) {
            fd.push([]);
            for (j in 0...n) fd[i].push(0.0);
        }
        for (i in 0...n)
            fd[i][0] = points[i].y;
        for (k in 1...n)
            for (i in 0...(n - k))
                fd[i][k] = fd[i + 1][k - 1] - fd[i][k - 1];
        return fd;
    }

    public static function printFiniteDifferences(points: Array<DataPoint>, fd: Array<Array<Float>>): String {
        var n  = points.length;
        var sb = new StringBuf();
        var w  = 11;
        sb.add(padR("i", 4));
        sb.add(padR("x_i", w));
        sb.add(padR("y_i", w));
        for (k in 1...n) sb.add(padR("Δ" + (k == 1 ? "" : Std.string(k)) + "y", w));
        sb.add("\n");
        sb.add(StringTools.rpad("", "-", 4 + w * (n + 1)) + "\n");
        for (i in 0...n) {
            sb.add(padR(Std.string(i), 4));
            sb.add(padR(fmt(points[i].x), w));
            for (k in 0...(n - i)) sb.add(padR(fmt(fd[i][k]), w));
            sb.add("\n");
        }
        sb.add("\nΔ^k y_0: ");
        for (k in 0...n) sb.add("Δ" + k + "=" + fmt(fd[0][k]) + "  ");
        sb.add("\n");
        return sb.toString();
    }

    public static function fmt(v: Float): String {
        if (Math.isNaN(v)) return "NaN";
        return Std.string(Math.round(v * 1e6) / 1e6);
    }

    static function padR(s: String, w: Int): String
        return StringTools.rpad(s, " ", w);
}

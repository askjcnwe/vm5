import DataLoader;

class Lagrange {

    // L_n(x) = Σ y_i * l_i(x)
    // l_i(x) = Π_{j≠i} (x - x_j) / (x_i - x_j)
    public static function interpolate(points: Array<DataPoint>, xVal: Float): Float {
        var n = points.length;
        var result = 0.0;
        for (i in 0...n)
            result += points[i].y * computeLi(points, i, xVal);
        return result;
    }

    public static function computeLi(points: Array<DataPoint>, i: Int, xVal: Float): Float {
        var n = points.length;
        var num = 1.0;
        var den = 1.0;
        for (j in 0...n) {
            if (j != i) {
                num *= (xVal - points[j].x);
                den *= (points[i].x - points[j].x);
            }
        }
        if (Math.abs(den) < 1e-15)
            throw 'Ошибка: знаменатель l_${i}(x) равен нулю.';
        return num / den;
    }

    public static function getBasisValues(points: Array<DataPoint>, xVal: Float): Array<Float> {
        return [for (i in 0...points.length) computeLi(points, i, xVal)];
    }

    // R_n(x) <= M^{n+1}/(n+1)! * |(x-x0)(x-x1)...(x-xn)|
    public static function errorBound(points: Array<DataPoint>, xVal: Float, Mn1: Float): Float {
        var n = points.length;
        var factorial = 1.0;
        for (k in 1...(n + 1)) factorial *= k;
        var prod = 1.0;
        for (p in points) prod *= Math.abs(xVal - p.x);
        return (Mn1 / factorial) * prod;
    }
}

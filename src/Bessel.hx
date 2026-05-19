/**
 * Interpolation/Bessel.hx
 * Интерполяционный многочлен Бесселя.
 *
 * Из 
 * Применяется при 0.25 ≤ |t| ≤ 0.75 (t близко к 0.5).
 * Строится по чётному числу узлов.
 * Центральный интервал: [x_0, x_1], t = (x - x_0)/h.
 *
 * P_n(x) =
 *   (y_0 + y_1)/2
 *   + (t - 1/2) * Δy_0
 *   + t(t-1)/2! * (Δ²y_{-1} + Δ²y_0)/2
 *   + (t-1/2)*t(t-1)/3! * Δ³y_{-1}
 *   + t(t-1)(t+1)(t-2)/4! * (Δ⁴y_{-2} + Δ⁴y_{-1})/2
 *   + (t-1/2)*t(t-1)(t+1)(t-2)/5! * Δ⁵y_{-2}
 *   + t(t-1)(t+1)(t-2)(t+2)(t-3)/6! * (Δ⁶y_{-3} + Δ⁶y_{-2})/2
 *   + ...
 *
 * При t = 0.5 :
 * P_n = (y_0+y_1)/2 + 1/8*(Δ²y_{-1}+Δ²y_0)/2 + 3/128*(Δ⁴y_{-2}+Δ⁴y_{-1})/2 + ...
 */

import DataLoader;
import DifferenceTable;

class Bessel {

    /**
     * Вычислить значение по формуле Бесселя.
     *
     * @param points ОТСОРТИРОВАННЫЕ равноотстоящие узлы
     * @param fd таблица конечных разностей
     * @param h шаг
     * @param leftIdx индекс левого из двух центральных узлов (x_0)
     *                т.е. x_0 = points[leftIdx], x_1 = points[leftIdx+1]
     * @param xVal точка интерполяции
     */
    public static function interpolate(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, leftIdx: Int, xVal: Float): Float {
        var t = (xVal - points[leftIdx].x) / h;
        var n = points.length;

        // Вспомогательная функция для получения fd с центрированием вокруг leftIdx
        // offset = смещение относительно leftIdx, order = порядок разности
        var getfd = function(offset: Int, order: Int): Float {
            var idx = leftIdx + offset;
            if (idx < 0 || idx >= n) return 0.0;
            if (order >= n - idx) return 0.0;
            return fd[idx][order];
        };

        // Определяем сколько пар доступно
        var mLeft  = leftIdx;         // сколько узлов слева от x_0
        var mRight = n - 2 - leftIdx; // сколько узлов справа от x_1
        var m = Std.int(Math.min(mLeft, mRight)); // число пар (s = 1, 2, ..., m)

        // Член 0-го порядка: (y_0 + y_1) / 2
        var result = (getfd(0, 0) + getfd(1, 0)) / 2.0;

        // Порядок 1: (t - 1/2) * Δy_0
        result += (t - 0.5) * getfd(0, 1);

        if (m >= 1) {
            // Порядок 2: t(t-1)/2! * (Δ²y_{-1} + Δ²y_0)/2
            var coeff2 = t * (t - 1.0) / factorial(2);
            var avg2 = (getfd(-1, 2) + getfd(0, 2)) / 2.0;
            result += coeff2 * avg2;

            // Порядок 3: (t-1/2)*t(t-1)/3! * Δ³y_{-1}
            var coeff3 = (t - 0.5) * t * (t - 1.0) / factorial(3);
            result += coeff3 * getfd(-1, 3);
        }

        if (m >= 2) {
            // Порядок 4: t(t-1)(t+1)(t-2)/4! * (Δ⁴y_{-2} + Δ⁴y_{-1})/2
            var coeff4 = t * (t - 1.0) * (t + 1.0) * (t - 2.0) / factorial(4);
            var avg4 = (getfd(-2, 4) + getfd(-1, 4)) / 2.0;
            result += coeff4 * avg4;

            // Порядок 5: (t-1/2)*t(t-1)(t+1)(t-2)/5! * Δ⁵y_{-2}
            var coeff5 = (t - 0.5) * t * (t - 1.0) * (t + 1.0) * (t - 2.0) / factorial(5);
            result += coeff5 * getfd(-2, 5);
        }

        if (m >= 3) {
            // Порядок 6: t(t-1)(t+1)(t-2)(t+2)(t-3)/6! * (Δ⁶y_{-3} + Δ⁶y_{-2})/2
            var coeff6 = t * (t-1.0) * (t+1.0) * (t-2.0) * (t+2.0) * (t-3.0) / factorial(6);
            var avg6 = (getfd(-3, 6) + getfd(-2, 6)) / 2.0;
            result += coeff6 * avg6;

            // Порядок 7: (t-1/2)*t(t-1)(t+1)(t-2)(t+2)(t-3)/7! * Δ⁷y_{-3}
            var coeff7 = (t - 0.5) * t * (t-1.0) * (t+1.0) * (t-2.0) * (t+2.0) * (t-3.0) / factorial(7);
            result += coeff7 * getfd(-3, 7);
        }

        // Общий случай для m >= 4+
        if (m >= 4) {
            for (s in 4...(m + 1)) {
                var k2 = 2 * s;     // чётный порядок
                var k2p1 = 2*s + 1; // нечётный порядок

                // Чётный член: Π_{j=-(s-1)}^{s} (t-j) / (2s)! * (Δ^{2s}y_{-s} + Δ^{2s}y_{-(s-1)})/2
                var prodEven = 1.0;
                for (j in 0...s) {
                    prodEven *= (t - j);           // (t)(t-1)...(t-(s-1))
                    if (j > 0) prodEven *= (t + j); // (t+1)(t+2)...(t+(s-1))
                }
                // Дополняем: *(t-s)*(t+(s-1)) для полного произведения
                prodEven *= (t - s);
                if (s >= 2) prodEven *= (t + (s - 1));
                var coeffEven = prodEven / factorial(k2);
                var avgEven = (getfd(-s, k2) + getfd(-(s-1), k2)) / 2.0;
                result += coeffEven * avgEven;

                // Нечётный член: (t-1/2) * тот же продукт / (2s+1)! * Δ^{2s+1}y_{-s}
                if (k2p1 < n) {
                    var coeffOdd = (t - 0.5) * prodEven / factorial(k2p1) * (t - s);
                    result += coeffOdd * getfd(-s, k2p1);
                }
            }
        }

        return result;
    }

    /**
     * Специальная формула Бесселя при t = 0.5 .
     * Используется для интерполирования точно в середине интервала.
     *
     * P_n = (y_0+y_{-1})/2 + 1/8*(Δ²y_{-1}+Δ²y_0)/2 + 3/128*(Δ⁴y_{-2}+Δ²y_{-1})/2 + ...
     * + (-1)^n * (1·3·5·...·(2n-1))² / (2^{2n}*(2n)!) * (Δ^{2n}y_{-n}+Δ^{2n}y_{-(n-1)})/2
     */
    public static function interpolateAtHalf(points: Array<DataPoint>, fd: Array<Array<Float>>, leftIdx: Int): Float {
        return interpolate(points, fd, points[1].x - points[0].x, leftIdx, points[leftIdx].x + (points[leftIdx+1].x - points[leftIdx].x) / 2.0);
    }

    /**
     * Оценка погрешности .
     * R_n ≈ h^{2n+1} * (Δ^{2n+2}y_{-n-1} + Δ^{2n+2}y_{-n}) / (2*(2n+1)!) * t(t²-1²)...(t²-n²)*(t-n-1)
     */
    public static function errorBound(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, leftIdx: Int, xVal: Float): Float {
        var t = (xVal - points[leftIdx].x) / h;
        var n = points.length;
        var mLeft  = leftIdx;
        var mRight = n - 2 - leftIdx;
        var m = Std.int(Math.min(mLeft, mRight));

        // Используем следующую доступную разность
        var nextOrder = 2 * m + 2;
        var idx1 = leftIdx - m - 1;
        var delta = 0.0;
        if (idx1 >= 0 && nextOrder < n - idx1) {
            delta = (fd[idx1][nextOrder] + fd[idx1 + 1][nextOrder]) / 2.0;
        }

        // t * (t²-1)...(t²-m²) * (t-m-1)
        var prod = Math.abs(t);
        for (j in 1...(m + 1)) prod *= Math.abs(t * t - j * j);
        prod *= Math.abs(t - m - 1);

        return Math.abs(delta) * prod / factorial(nextOrder);
    }

    /**
     * Проверка применимости: 0.25 ≤ |t| ≤ 0.75.
     */
    public static function checkApplicability(points: Array<DataPoint>, h: Float, leftIdx: Int, xVal: Float): String {
        var t = (xVal - points[leftIdx].x) / h;
        var absT = Math.abs(t);
        if (absT < 0.25 || absT > 0.75) {
            return 'ПРЕДУПРЕЖДЕНИЕ: |t| = ${DifferenceTable.fmt(absT)}. '
                 + 'Формула Бесселя применяется при 0.25 ≤ |t| ≤ 0.75. '
                 + (absT < 0.25 ? 'Рекомендуется формула Стирлинга.' : 'Рекомендуется формула Ньютона.');
        }
        return 'OK: |t| = ${DifferenceTable.fmt(absT)}, формула Бесселя применима (0.25 ≤ |t| ≤ 0.75).';
    }

    static function factorial(n: Int): Float {
        var f = 1.0;
        for (i in 2...(n + 1)) f *= i;
        return f;
    }
}

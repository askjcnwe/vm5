typedef DataPoint = { x: Float, y: Float };

enum GeneratorFunction {
    SinX;
    CosX;
    ExpX;
    X2;
}

class DataLoader {

    public static function fromArrays(xs: Array<Float>, ys: Array<Float>): Array<DataPoint> {
        if (xs.length != ys.length)
            throw "Ошибка: количество значений x и y не совпадает!";
        if (xs.length < 2)
            throw "Ошибка: недостаточно точек (минимум 2)!";
        for (i in 0...xs.length) {
            for (j in (i + 1)...xs.length) {
                if (Math.abs(xs[i] - xs[j]) < 1e-12)
                    throw 'Ошибка: повторяющееся значение x[${i}] = x[${j}] = ${xs[i]}. Узлы должны быть различны!';
            }
        }
        var result: Array<DataPoint> = [];
        for (i in 0...xs.length)
            result.push({ x: xs[i], y: ys[i] });
        return result;
    }

    public static function fromString(content: String): Array<DataPoint> {
        var lines   = content.split("\n");
        var points: Array<DataPoint> = [];
        var lineNum = 0;
        for (raw in lines) {
            lineNum++;
            var line = StringTools.trim(raw);
            if (line == "" || StringTools.startsWith(line, "#")) continue;
            line = StringTools.replace(line, ",",  " ");
            line = StringTools.replace(line, ";",  " ");
            line = StringTools.replace(line, "\t", " ");
            var ereg = ~/  +/g;
            line = ereg.replace(line, " ");
            var parts = line.split(" ");
            if (parts.length < 2)
                throw 'Ошибка формата в строке ${lineNum}: "${raw}". Ожидается "x y"';
            var x = Std.parseFloat(parts[0]);
            var y = Std.parseFloat(parts[1]);
            if (Math.isNaN(x) || Math.isNaN(y))
                throw 'Ошибка: некорректные числа в строке ${lineNum}: "${raw}"';
            points.push({ x: x, y: y });
        }
        if (points.length < 2)
            throw "Ошибка: в файле недостаточно точек (минимум 2)!";
        for (i in 0...points.length) {
            for (j in (i + 1)...points.length) {
                if (Math.abs(points[i].x - points[j].x) < 1e-12)
                    throw 'Ошибка: повторяющееся значение x = ${points[i].x} в строках ${i+1} и ${j+1}!';
            }
        }
        return points;
    }

    public static function generate(func: GeneratorFunction, a: Float, b: Float, n: Int): Array<DataPoint> {
        if (n < 2)  throw "Ошибка: количество точек должно быть не менее 2!";
        if (a >= b) throw "Ошибка: левый конец интервала должен быть меньше правого!";
        var points: Array<DataPoint> = [];
        var h = (b - a) / (n - 1);
        for (i in 0...n)
            points.push({ x: a + i * h, y: evalFunc(func, a + i * h) });
        return points;
    }

    public static function evalFunc(func: GeneratorFunction, x: Float): Float {
        return switch (func) {
            case SinX: Math.sin(x);
            case CosX: Math.cos(x);
            case ExpX: Math.exp(x);
            case X2:   x * x;
        };
    }

    public static function funcName(func: GeneratorFunction): String {
        return switch (func) {
            case SinX: "sin(x)";
            case CosX: "cos(x)";
            case ExpX: "exp(x)";
            case X2:   "x²";
        };
    }

    public static function sortByX(points: Array<DataPoint>): Array<DataPoint> {
        var copy = points.copy();
        copy.sort(function(a, b) {
            if (a.x < b.x) return -1;
            if (a.x > b.x) return 1;
            return 0;
        });
        return copy;
    }

    public static function isEquallySpaced(points: Array<DataPoint>, eps: Float = 1e-9): Bool {
        if (points.length < 2) return true;
        var h = points[1].x - points[0].x;
        for (i in 2...points.length)
            if (Math.abs((points[i].x - points[i - 1].x) - h) > eps) return false;
        return true;
    }

    public static function getStep(points: Array<DataPoint>): Float {
        if (points.length < 2) throw "Недостаточно точек!";
        return points[1].x - points[0].x;
    }
}

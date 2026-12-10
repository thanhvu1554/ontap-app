"""Máy tính an toàn cho bot chat: thay cho `python3 -c` (chạy được mã tùy ý trên box).

Dùng: python3 tinh.py "x = 3; sqrt(x**2 + 16)"   → in giá trị mỗi biểu thức.
Chỉ có số, biến, phép tính, so sánh, if/else một dòng, list/tuple, comprehension và các hàm toán bên dưới:
không thuộc tính, không chuỗi, không import, không đọc ghi file.
"""
import ast
import math
import os
import sys
import threading
from fractions import Fraction

GIOI_HAN = 100_000


def _range(*a):
    r = range(*a)
    if len(r) > GIOI_HAN:
        raise ValueError("dãy quá dài")
    return r


def _mu(a, b):
    if abs(b) > 1000 or (isinstance(a, int) and a.bit_length() * max(1, abs(b)) > 20_000):
        raise ValueError("lũy thừa quá lớn")
    return a ** b


def _nhan(a, b):
    if not all(isinstance(x, (int, float, complex, Fraction)) for x in (a, b)):
        raise ValueError("chỉ nhân số")
    return a * b


def _giai_thua(n):
    if n > 1000:
        raise ValueError("giai thừa quá lớn")
    return math.factorial(n)


def _to_hop(f):
    def g(n, k):
        if n > 5000:
            raise ValueError("số quá lớn")
        return f(n, k)
    return g


def nghiem2(a, b, c):
    """Nghiệm thực của ax² + bx + c = 0."""
    if a == 0:
        return [] if b == 0 else [-c / b]
    d = b * b - 4 * a * c
    return [] if d < 0 else sorted({(-b - math.sqrt(d)) / (2 * a), (-b + math.sqrt(d)) / (2 * a)})


def he(A, B):
    """Nghiệm hệ tuyến tính A·x = B (Cramer/Gauss bằng phân số); None nếu không có nghiệm duy nhất."""
    n = len(A)
    if n > 8 or len(B) != n or any(len(r) != n for r in A):
        raise ValueError("hệ phải vuông, tối đa 8 ẩn")
    M = [[Fraction(x) for x in r] + [Fraction(y)] for r, y in zip(A, B)]
    for i in range(n):
        p = next((r for r in range(i, n) if M[r][i] != 0), None)
        if p is None:
            return None
        M[i], M[p] = M[p], M[i]
        M[i] = [x / M[i][i] for x in M[i]]
        for r in range(n):
            if r != i:
                M[r] = [x - M[r][i] * y for x, y in zip(M[r], M[i])]
    return [r[n] for r in M]


HAM = {k: getattr(math, k) for k in ("sqrt", "sin", "cos", "tan", "asin", "acos", "atan", "atan2", "log", "log10", "exp",
                                     "floor", "ceil", "gcd", "hypot", "radians", "degrees", "pi", "e")}
HAM.update(abs=abs, round=round, min=min, max=max, sum=sum, len=len, sorted=sorted, range=_range, int=int, float=float,
           Fraction=Fraction, factorial=_giai_thua, comb=_to_hop(math.comb), perm=_to_hop(math.perm),
           nghiem2=nghiem2, he=he, all=all, any=any)

DUOC = (ast.Module, ast.Expr, ast.Assign, ast.Name, ast.Load, ast.Store, ast.Constant, ast.BinOp, ast.UnaryOp, ast.BoolOp,
        ast.Compare, ast.IfExp, ast.Call, ast.List, ast.Tuple, ast.ListComp, ast.GeneratorExp, ast.comprehension,
        ast.Subscript, ast.Slice, ast.operator, ast.unaryop, ast.boolop, ast.cmpop)


class _Doi(ast.NodeTransformer):
    """a ** b và a * b đi qua hàm có giới hạn."""

    def visit_BinOp(self, n):
        self.generic_visit(n)
        ham = {ast.Pow: "_mu", ast.Mult: "_nhan"}.get(type(n.op))
        return ast.copy_location(ast.Call(ast.Name(ham, ast.Load()), [n.left, n.right], []), n) if ham else n


def tinh(ma):
    """Trả list giá trị (chuỗi) của các biểu thức trong `ma`."""
    if len(ma) > 4000:
        raise ValueError("biểu thức quá dài")
    cay = ast.parse(ma.replace("^", "**"))
    for n in ast.walk(cay):
        if not isinstance(n, DUOC):
            raise ValueError(f"không cho phép {type(n).__name__}")
        if isinstance(n, ast.LShift):
            raise ValueError("không cho phép dịch bit")
        if isinstance(n, ast.Constant) and not isinstance(n.value, (int, float, bool)):
            raise ValueError("chỉ nhận số")
        if isinstance(n, ast.Name) and n.id.startswith("_"):
            raise ValueError("tên không hợp lệ")
        if isinstance(n, ast.Call) and not (isinstance(n.func, ast.Name) and n.func.id in HAM and not n.keywords):
            raise ValueError("hàm không có trong danh sách")
        if isinstance(n, ast.Assign) and not all(isinstance(t, ast.Name) and t.id not in HAM for t in n.targets):
            raise ValueError("chỉ gán cho một biến mới")
    cay = ast.fix_missing_locations(_Doi().visit(cay))
    g = {"__builtins__": {}, "_mu": _mu, "_nhan": _nhan, **HAM}
    out = []
    for n in cay.body:
        if isinstance(n, ast.Expr):
            v = eval(compile(ast.Expression(n.value), "<tinh>", "eval"), g)
            out.append(str(list(v) if isinstance(v, range) else [str(x) for x in v] if isinstance(v, list) else v)[:2000])
        else:
            exec(compile(ast.Module([n], []), "<tinh>", "exec"), g)
    return out


def main():
    try:
        import resource
        resource.setrlimit(resource.RLIMIT_AS, (256 << 20, 256 << 20))
        resource.setrlimit(resource.RLIMIT_CPU, (5, 5))
    except (ImportError, ValueError, OSError):
        pass
    t = threading.Timer(5, lambda: os._exit(2))
    t.daemon = True
    t.start()
    sys.stdout.reconfigure(encoding="utf-8")
    try:
        print("\n".join(tinh(" ".join(sys.argv[1:]))))
    except Exception as e:
        print(f"Lỗi: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()

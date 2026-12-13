class_name DetMath

## Maths that comes out bit-for-bit the same in every build of the game.
##
## Online, every machine must compute exactly the same numbers (lockstep). Plain + - * / and sqrt
## are exact IEEE operations, the same everywhere, but sin, cos, exp, pow, atan2... come from each
## platform's maths library, and the browser build's (WebAssembly, Emscripten's) and the Windows
## download's can differ in the last bit. One bit in a position snowballs into a desync, so
## a browser and a PC couldn't play together. The simulation uses these instead: built from
## + - * / and sqrt only, so they give identical answers on every machine. (Accurate to a few bits
## of a double: far closer than any game needs.) Purely visual code can keep the built-in ones.

const PIO2_HI := 1.5707963267948966      # pi / 2, split in two so the reduction keeps its digits
const PIO2_LO := 6.123233995736766e-17
const TWO_OVER_PI := 0.6366197723675814
const LN2_HI := 0.6931471803691238       # ln 2, split the same way
const LN2_LO := 1.9082149292705877e-10
const INV_LN2 := 1.4426950408889634


static func sin(x: float) -> float:
	var k := roundf(x * TWO_OVER_PI)
	var r := (x - k * PIO2_HI) - k * PIO2_LO
	match posmod(int(k), 4):
		0:
			return _sin_poly(r)
		1:
			return _cos_poly(r)
		2:
			return -_sin_poly(r)
	return -_cos_poly(r)


static func cos(x: float) -> float:
	var k := roundf(x * TWO_OVER_PI)
	var r := (x - k * PIO2_HI) - k * PIO2_LO
	match posmod(int(k), 4):
		0:
			return _cos_poly(r)
		1:
			return -_sin_poly(r)
		2:
			return -_cos_poly(r)
	return _sin_poly(r)


## |r| <= pi/4
static func _sin_poly(r: float) -> float:
	var r2 := r * r
	return r + r * r2 * (-1.0 / 6.0 + r2 * (1.0 / 120.0 + r2 * (-1.0 / 5040.0 + r2 * (1.0 / 362880.0
		+ r2 * (-1.0 / 39916800.0 + r2 * (1.0 / 6227020800.0 + r2 * (-1.0 / 1307674368000.0)))))))


static func _cos_poly(r: float) -> float:
	var r2 := r * r
	return 1.0 + r2 * (-0.5 + r2 * (1.0 / 24.0 + r2 * (-1.0 / 720.0 + r2 * (1.0 / 40320.0
		+ r2 * (-1.0 / 3628800.0 + r2 * (1.0 / 479001600.0 + r2 * (-1.0 / 87178291200.0)))))))


static func tan(x: float) -> float:
	return sin(x) / cos(x)


## e^x
static func exp(x: float) -> float:
	if x > 700.0:
		return INF
	if x < -700.0:
		return 0.0
	var k := roundf(x * INV_LN2)
	var r := (x - k * LN2_HI) - k * LN2_LO    # |r| <= ln2 / 2
	var p := 1.0 + r * (1.0 + r * (1.0 / 2.0 + r * (1.0 / 6.0 + r * (1.0 / 24.0 + r * (1.0 / 120.0 + r * (1.0 / 720.0
		+ r * (1.0 / 5040.0 + r * (1.0 / 40320.0 + r * (1.0 / 362880.0 + r * (1.0 / 3628800.0 + r * (1.0 / 39916800.0
		+ r * (1.0 / 479001600.0))))))))))))
	return p * _two_to(int(k))


## 2^n, exactly (doubling and halving are exact).
static func _two_to(n: int) -> float:
	var v := 1.0
	var b := 2.0 if n >= 0 else 0.5
	var m := absi(n)
	while m > 0:
		if m & 1:
			v *= b
		b *= b
		m >>= 1
	return v


## The natural log (x > 0).
static func log(x: float) -> float:
	if x <= 0.0:
		return -INF if x == 0.0 else NAN
	if is_inf(x):
		return INF
	var e := 0
	var m := x
	while m > 1.5:    # (m into [0.75, 1.5): halving and doubling are exact)
		m *= 0.5
		e += 1
	while m < 0.75:
		m *= 2.0
		e -= 1
	var s := (m - 1.0) / (m + 1.0)    # |s| <= 0.2: log m = 2 atanh s
	var s2 := s * s
	var series := s * (2.0 + s2 * (2.0 / 3.0 + s2 * (2.0 / 5.0 + s2 * (2.0 / 7.0 + s2 * (2.0 / 9.0 + s2 * (2.0 / 11.0
		+ s2 * (2.0 / 13.0 + s2 * (2.0 / 15.0 + s2 * (2.0 / 17.0 + s2 * (2.0 / 19.0 + s2 * (2.0 / 21.0)))))))))))
	return e * LN2_HI + (series + e * LN2_LO)


## x^y. A whole-number y is repeated multiplication (exact as can be); otherwise e^(y ln x).
static func pow(x: float, y: float) -> float:
	if y == floorf(y) and absf(y) <= 64.0:
		return powi(x, int(y))
	if x < 0.0:
		return NAN
	if x == 0.0:
		return 0.0 if y > 0.0 else INF
	return exp(y * log(x))


static func powi(x: float, n: int) -> float:
	var v := 1.0
	var b := x
	var m := absi(n)
	while m > 0:
		if m & 1:
			v *= b
		b *= b
		m >>= 1
	return v if n >= 0 else 1.0 / v


static func atan(t: float) -> float:
	var neg := t < 0.0
	var a := absf(t)
	var big := a > 1.0
	if big:
		a = 1.0 / a
	# two half-angle steps: atan a = 2 atan(a / (1 + sqrt(1 + a^2))), so |a| <= tan(pi/16) ~ 0.2
	a = a / (1.0 + sqrt(1.0 + a * a))
	a = a / (1.0 + sqrt(1.0 + a * a))
	var a2 := a * a
	var r := a * (1.0 + a2 * (-1.0 / 3.0 + a2 * (1.0 / 5.0 + a2 * (-1.0 / 7.0 + a2 * (1.0 / 9.0 + a2 * (-1.0 / 11.0
		+ a2 * (1.0 / 13.0 + a2 * (-1.0 / 15.0 + a2 * (1.0 / 17.0 + a2 * (-1.0 / 19.0 + a2 * (1.0 / 21.0)))))))))))
	r *= 4.0
	if big:
		r = (PIO2_HI - r) + PIO2_LO
	return -r if neg else r


static func atan2(y: float, x: float) -> float:
	if x == 0.0:
		if y == 0.0:
			return 0.0
		return PIO2_HI if y > 0.0 else -PIO2_HI
	var a := atan(y / x)
	if x > 0.0:
		return a
	return a + PI if y >= 0.0 else a - PI


static func asin(x: float) -> float:
	return atan2(x, sqrt(maxf(0.0, 1.0 - x * x)))


static func acos(x: float) -> float:
	return atan2(sqrt(maxf(0.0, 1.0 - x * x)), x)


# --- the vector helpers the simulation uses ---

## Vector2.angle()
static func angle(v: Vector2) -> float:
	return atan2(v.y, v.x)


## Vector2.from_angle()
static func from_angle(a: float) -> Vector2:
	return Vector2(cos(a), sin(a))


## Vector2.rotated()
static func rotated(v: Vector2, a: float) -> Vector2:
	var c := cos(a)
	var s := sin(a)
	return Vector2(v.x * c - v.y * s, v.x * s + v.y * c)


## Vector2.angle_to()
static func angle_to(a: Vector2, b: Vector2) -> float:
	return atan2(a.cross(b), a.dot(b))


## Vector2.angle_to_point()
static func angle_to_point(a: Vector2, b: Vector2) -> float:
	return angle(b - a)


## Basis(Vector3.UP, a) * v: v turned about the vertical axis.
static func yaw(v: Vector3, a: float) -> Vector3:
	var c := cos(a)
	var s := sin(a)
	return Vector3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c)


## ease()
static func ease(x: float, curve: float) -> float:
	x = clampf(x, 0.0, 1.0)
	if curve > 0.0:
		return pow(x, curve) if curve >= 1.0 else 1.0 - pow(1.0 - x, 1.0 / curve)
	if curve < 0.0:
		if x < 0.5:
			return pow(x * 2.0, -curve) * 0.5
		return (1.0 - pow(1.0 - (x - 0.5) * 2.0, -curve)) * 0.5 + 0.5
	return 0.0

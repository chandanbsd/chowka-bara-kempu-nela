// The board as exact shapes, for floors where it is inlaid by a craftsman
// rather than drawn by hand. Everything here is measured in squares.
uniform float squares = 5.0;
uniform float square = 1.0;

const float TURN = 6.28318530718;

// How much of `q` one pixel covers.
float pixel(vec2 q) { return max(length(dFdx(q)), length(dFdy(q))); }

// 1 inside a shape whose edge is at distance 0, smooth over one pixel. Where a
// pattern repeats, d jumps, so its slope is never trusted beyond `px`.
float inside(float d, float px) {
	float w = clamp(fwidth(d), 0.0008, px);
	return 1.0 - smoothstep(-w, w, d);
}

// Distance to the nearest line of the grid.
float grid(vec2 q) {
	float h = squares * 0.5;
	vec2 a = abs(q);
	vec2 near = abs(fract(q + h + 0.5) - 0.5);
	vec2 past = max(a - h, 0.0);
	float upright = length(vec2(a.x > h ? past.x : near.x, past.y));
	float across = length(vec2(a.y > h ? past.y : near.y, past.x));
	return min(upright, across);
}

// 1 on the squares where pieces are safe: the four homes and the centre.
float safe(vec2 q) {
	vec2 id = floor(q + squares * 0.5);
	float mid = floor(squares * 0.5);
	float last = squares - 1.0;
	bool home = (id.x == mid && (id.y == 0.0 || id.y == last)) || (id.y == mid && (id.x == 0.0 || id.x == last));
	return (home || (id.x == mid && id.y == mid)) ? 1.0 : 0.0;
}

vec2 within(vec2 q) { return fract(q + squares * 0.5) - 0.5; }

// Distance to a cross from corner to corner of a square.
float cross_in(vec2 c, float reach) {
	vec2 a = abs(c);
	float along = (a.x + a.y) * 0.70710678;
	return max(abs(a.x - a.y) * 0.70710678, along - reach);
}

// Distance to the edge of a flower with n petals.
float flower(vec2 c, float n, float inner, float outer, float turn) {
	float r = length(c);
	float a = atan(c.y, c.x) + turn;
	float edge = inner + (outer - inner) * pow(abs(cos(a * n * 0.5)), 0.7);
	return (r - edge) * 0.75;
}

// A band that runs round the board. x is along the side, in squares from the
// middle, y is outwards from the middle of the band. z is 1 at the corners.
vec3 band(vec2 q, float middle) {
	vec2 a = abs(q);
	bool side = a.x > a.y;
	float corner = min(a.x, a.y) > middle - 0.26 ? 1.0 : 0.0;
	return vec3(side ? q.y : q.x, max(a.x, a.y) - middle, corner);
}

// A scrolling stem with a flower in every bend. Returns stem and leaf, flower.
vec2 creeper(vec2 p, float px) {
	float w = 0.115 * sin(p.x * TURN);
	float steep = 0.115 * TURN * cos(p.x * TURN);
	float stem = inside(abs(p.y - w) / sqrt(1.0 + steep * steep) - 0.012, px);
	float k = floor(p.x * 2.0);
	float s = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
	vec2 c = vec2(p.x - (k + 0.5) * 0.5, p.y + s * 0.045);
	float bloom = inside(flower(c, 6.0, 0.035, 0.092, 0.0), px) * (1.0 - inside(length(c) - 0.022, px));
	vec2 l = vec2(p.x - (k + 0.5) * 0.5, p.y - s * 0.165);
	float leaf = 0.0;
	for (int i = -1; i <= 1; i += 2) {
		vec2 m = l - vec2(float(i) * 0.105, 0.0);
		m = mat2(vec2(0.86, float(i) * 0.5), vec2(-float(i) * 0.5, 0.86)) * m;
		leaf = max(leaf, inside(length(m * vec2(1.0, 2.6)) - 0.062, px));
	}
	return vec2(max(stem, leaf), bloom);
}

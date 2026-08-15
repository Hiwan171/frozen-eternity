#define PI 3.14159265359

mat3 fromEuler(vec3 ang) {
	vec2 a1 = vec2(sin(ang.x),cos(ang.x));
    vec2 a2 = vec2(sin(ang.y),cos(ang.y));
    vec2 a3 = vec2(sin(ang.z),cos(ang.z));
    mat3 m;
    m[0] = vec3(a1.y*a3.y+a1.x*a2.x*a3.x,a1.y*a2.x*a3.x+a3.y*a1.x,-a2.y*a3.x);
	m[1] = vec3(-a2.y*a1.x,a1.y*a2.y,a2.x);
	m[2] = vec3(a3.y*a1.x*a2.x+a1.y*a3.x,a1.x*a3.x-a1.y*a3.y*a2.x,a2.y*a3.y);
	return m;
}

vec3 toLinear(vec3 c) { return pow(c, vec3(2.2)); }
float triangle(float x) { return abs(fract(x) * 2.0 - 1.0); }

bool intersectionPlane(vec3 ro, vec3 rd, out vec3 p) {
    float t = -ro.y / rd.y;
    if(t < 0.0) return false;
    p = ro + rd * t;
    return true;
}

float hash11(float p) {
    p = fract(p * .1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash12(vec2 p) {
	vec3 p3  = fract(vec3(p.xyx) * .1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float hash13(vec3 p3) {
	p3  = fract(p3 * .1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
    p3 += dot(p3, p3.yzx+33.33);
    return fract((p3.xx+p3.yz)*p3.zy);
}

float noise1(float x) {
    float i = floor(x);
    float f = fract(x);
    f = f*f*(3.0-2.0*f);
    return mix(hash11(i), hash11(i+1.0), f);
}

float noise12(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f*f*(3.0-2.0*f);
    return mix( mix( hash12( i + vec2(0.0,0.0) ), 
                     hash12( i + vec2(1.0,0.0) ), u.x),
                mix( hash12( i + vec2(0.0,1.0) ), 
                     hash12( i + vec2(1.0,1.0) ), u.x), u.y);
}

float noise13(vec3 x) {
    vec3 p = floor(x);
    vec3 f = fract(x);
    f = f*f*(3.0-2.0*f);
    return mix(mix(mix( hash13(p+vec3(0,0,0)), hash13(p+vec3(1,0,0)),f.x),
                   mix( hash13(p+vec3(0,1,0)), hash13(p+vec3(1,1,0)),f.x),f.y),
               mix(mix( hash13(p+vec3(0,0,1)), hash13(p+vec3(1,0,1)),f.x),
                   mix( hash13(p+vec3(0,1,1)), hash13(p+vec3(1,1,1)),f.x),f.y),f.z);
}

vec2 noise2(vec2 x) {
    vec2 p = floor(x);
    vec2 f = fract(x);
    f = f*f*(3.0-2.0*f);
    vec2 res = mix( mix( hash22(p + vec2(0,0)), hash22(p + vec2(1,0)), f.x),
                    mix( hash22(p + vec2(0,1)), hash22(p + vec2(1,1)), f.x), f.y);
    return res - 0.5;
}

float fbm1(float x) {
    float v = 0.0;
    float a = 0.5;
    for (int i=0; i<4; i++) {
        v += a * noise1(x);
        x = x * 2.0;
        a *= 0.5;
    }
    return v;
}

float fbm2(vec2 p, float t) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.866, 0.5, -0.5, 0.866);
    for (int i = 0; i < 5; ++i) {
        v += a * noise12(p + t);
        p = rot * p * 2.0 + vec2(100.0);
        a *= 0.5;
    }
    return v;
}

float fbmClouds(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.866, 0.5, -0.5, 0.866);
    for (int i = 0; i < 5; ++i) {
        v += a * noise12(p);
        p = rot * p * 2.0 + vec2(100.0);
        a *= 0.5;
    }
    return v;
}

vec3 voronoi( in vec2 x ) {
    vec2 p = floor( x );
    vec2 f = fract( x );
    float res = 8.0;
    vec2 mr;
    for( int j=-1; j<=1; j++ )
    for( int i=-1; i<=1; i++ ) {
        vec2 b = vec2( float(i), float(j) );
        vec2 r = vec2( b ) - f + hash22( p + b );
        float d = dot( r, r );
        if( d < res ) {
            res = d;
            mr = r;
        }
    }
    return vec3( sqrt( res ), mr );
}

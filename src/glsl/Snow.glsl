/*
 * "Frozen Lake" by Alexander Alekseev aka TDM - 2019
 * License Creative Commons Attribution-NonCommercial-ShareAlike 3.0 Unported License.
 * Contact: tdmaav@gmail.com
 */

//#define LOW_END

const float THRESHOLD 	= 0.001;
const float EPSILON 	= 5e-3;

const float HEIGHT_POWER = 5.0;
const float CRACKS_SCALE = 0.6;
const float CRACKS_THICKNESS = 0.9;
const float CRACKS_ALPHA = 0.8;
const float REFRACTION = 0.8;
const float BUBBLES_BRIGHTNESS = 0.4;
const vec3 SNOW_COLOR = vec3(0.85,0.98,1.0);
const vec3 FOG_COLOR = vec3(0.0,0.04,0.05);
const vec3 DEEP_COLOR = vec3(0.0,0.12,0.2);
const vec3 CRACKS_COLOR = vec3(0.3,0.95,1.0) * 1.2;
const vec3 CRACKS_COLOR_TOP = vec3(1.6);
const vec3 MOUNTAINS_COLOR = vec3(0.04,0.02,0.0);

// tracing

float mapCracks1(vec3 p) {
    const float SCALE = 0.1;
    p.x += sin(p.z*0.2) * 2.0;
    p.x += triangle(p.z * 0.053) * 2.0;
    p.z += triangle(p.x * 0.103) * 2.0;
    return voronoi(p.xz*SCALE).x / SCALE * 0.9;
}

float mapCracks2(vec3 p) {
    const float SCALE = 0.25;
    p.x += triangle(p.z * 0.153) * 1.5;
    p.z += triangle(p.x * 0.203) * 1.5;
    return voronoi(p.xz*SCALE).x / SCALE * 0.9;
}

vec2 traceCracks1(vec3 ori, vec3 dir, out vec3 p) {
    float t = 0.0;
    float d = 0.0;
    for(int i = 0; i < 10; i++) {
        p = ori + dir * t;
        d = mapCracks1(p);
        if(d < THRESHOLD) break;
        t += d * 0.9;
    } 
    return vec2(d,t);
}
vec2 traceCracks2(vec3 ori, vec3 dir, float s, out vec3 p) {
    float t = 0.0;
    float d = 0.0;
    for(int i = 0; i < 8; i++) {
        p = ori + dir * t;
        d = mapCracks2(p*s);
        if(d < THRESHOLD) break;
        t += d * 0.9;
    } 
    return vec2(d,t);
}
vec2 traceCracks3(vec3 ori, vec3 dir, out vec3 p) {
    float t = 0.0;
    float d = 0.0;
    for(int i = 0; i < 3; i++) {
        p = ori + dir * t;
        d = mapCracks1(p*0.7);
        if(d < THRESHOLD) break;
        t += d;
    } 
    return vec2(d,t);
}
vec2 getNormalCracks1(vec3 p) {
    float t = mapCracks1(p);
    vec2 n;
    n.x = mapCracks1(vec3(p.x+EPSILON,p.y,p.z)) - t;
    n.y = mapCracks1(vec3(p.x,p.y,p.z+EPSILON)) - t;
    return normalize(n);
}
vec2 getNormalCracks2(vec3 p) {
    float t = mapCracks2(p);
    vec2 n;
    n.x = mapCracks2(vec3(p.x+EPSILON,p.y,p.z)) - t;
    n.y = mapCracks2(vec3(p.x,p.y,p.z+EPSILON)) - t;
    return normalize(n);
}

float mapTerrain(vec2 pos) {
    vec2 p = pos * 0.015;
    float h = 0.0;
    float a = 1.0;
    mat2 rot = mat2(0.8, -0.6, 0.6, 0.8);
    for(int i=0; i<6; i++) {
        float n = noise12(p);
        n = 1.0 - abs(n * 2.0 - 1.0); // ridged
        h += a * pow(n, 2.0);
        p = rot * p * 2.0;
        a *= 0.45;
    }
    
    float height = h * 60.0 - 15.0;
    
    // Clear a huge circle around the camera origin to form a valley for the lake
    float dist = length(pos);
    float valley = smoothstep(100.0, 250.0, dist);
    
    return height * valley - (1.0 - valley) * 50.0;
}

vec3 calcTerrainNormal(vec3 p) {
    vec2 e = vec2(0.1, 0.0);
    return normalize(vec3(
        mapTerrain(p.xz + e.xy) - mapTerrain(p.xz - e.xy),
        2.0 * e.x,
        mapTerrain(p.xz + e.yx) - mapTerrain(p.xz - e.yx)
    ));
}

vec3 getSkyBg(vec3 rd) {
    float e_y = max(rd.y, 0.0);
    vec3 ret = mix(vec3(0.08, 0.15, 0.2), vec3(0.0, 0.01, 0.02), e_y * 2.5);
    
    float starNoise = hash13(rd * 800.0);
    float stars = pow(starNoise, 300.0) * 15.0;
    stars *= (sin(iTime * 0.5 + hash13(rd * 100.0) * 20.0) * 0.3 + 0.7);
    ret += vec3(stars) * smoothstep(0.05, 0.8, e_y);
    
    float aurora = fbmClouds(rd.xz * 3.0 + vec2(iTime * 0.05, 0.0));
    ret += vec3(0.0, 0.6, 0.8) * pow(aurora, 3.0) * smoothstep(0.0, 0.5, e_y) * 1.5;
    
    vec3 p;
    if (intersectionPlane(vec3(0.0, 300.0, 0.0), rd, p)) {
        float cloudDensity = fbmClouds(p.xz * 1.0 + vec2(iTime * 1.5, 0.0));
        cloudDensity = smoothstep(0.4, 0.9, cloudDensity);
        vec3 cloudColor = vec3(0.7, 0.8, 0.9);
        ret = mix(ret, cloudColor, cloudDensity * 0.5);
    }
    
    return ret;
}

vec3 getTerrainColor(vec3 p, vec3 rd, vec3 cam) {
    vec3 n = calcTerrainNormal(p);
    vec3 lightDir = normalize(vec3(-0.5, 0.4, 0.5));
    float dif = max(dot(n, lightDir), 0.0);
    
    float slope = 1.0 - n.y; 
    
    vec3 rockColor = vec3(0.05, 0.06, 0.07);
    vec3 snowColor = vec3(0.8, 0.9, 1.0);
    
    // Altitude-based snow
    float snowCoverage = smoothstep(0.7, 0.3, slope + noise12(p.xz * 0.5) * 0.2 - p.y * 0.01);
    
    vec3 col = mix(rockColor, snowColor, snowCoverage);
    col *= (dif * 0.8 + 0.2);
    
    float dist = length(p - cam);
    float fog = 1.0 - exp(-0.003 * dist);
    vec3 skyBg = mix(vec3(0.08, 0.15, 0.2), vec3(0.0, 0.01, 0.02), max(rd.y, 0.0) * 2.5);
    col = mix(col, skyBg, fog);
    
    return col;
}

// snow

float getSnowWindMask(in vec2 p, float t) {
    float amp = 0.5;
    float frq = 1.0;
    float wrt = t*2.0;
    p.x += sin(frq*p.y + wrt*0.9) * amp;
    p.y += cos(frq*p.x*1.5 + wrt*0.8) * amp;
    p.x += sin(frq*p.y*1.9 + wrt*0.7) * amp;
    p.y += cos(frq*p.x*1.7 + wrt*0.6) * amp;
    
    float wind = fbm2(p,t*8.0);
    wind = wind * 0.5 + 0.5;
    return wind * wind;
}

float getSnowMask(in vec2 p) {
    mat2 m = mat2( 1.6,  1.2, -1.2,  1.6 );
    float a = 1.0;
    float w = 1.0;
    float f = noise12( p );
    for(int i = 0; i < 6; i++) {
        p = m * p; a /= 1.5;
        f += a * (abs(noise12( p )));
        w += a;
    }
    f /= w;
    f = smoothstep(0.55,0.65,f);
    f = pow(f,0.25);
    f = f * 0.9;
    
#ifdef WIND
    p *= 0.02;
    p.x *= 0.5;
    float wind = getSnowWindMask(p,iTime * 0.25);
    wind = max(wind, getSnowWindMask(p,iTime * 0.25 + 1.5));
    wind *= wind;
    wind *= 0.5;    
    return max(f, wind);
#else
    return f;
#endif
}

vec3 getObjectColor(in vec3 p, const in vec3 cam, in vec3 e) {
    vec3 op = p;
    vec3 dir = e;
    const vec3 n = vec3(0.0,1.0,0.0);
    float depth = length(p - cam);
    float depth_f = max(depth*0.8, 1.0);
    p *= CRACKS_SCALE;
    
    
    // global thickness modulation
    float gth = 0.6 + 0.8 * smoothstep(0.2,0.8, noise13(p*0.05));    
    gth *= CRACKS_THICKNESS;
    
    // crack depth
    vec3 cp;
    vec3 norm = vec3(1.0,noise2(p.xz*3.)*0.2);
    norm.yz += noise2(p.xz*10.)*0.2;
    norm.x *= depth_f;    
    norm = normalize(norm.yxz);
    e.xz += norm.xz * REFRACTION;
        
    traceCracks1(p,e,cp);
    vec2 cr1_normal = getNormalCracks1(cp);
    float crack_depth = abs(cp.y - p.y);
    crack_depth = pow(max(1.0-crack_depth*0.2/gth, 0.0),HEIGHT_POWER) * 0.6;
    crack_depth *= 0.5 + 0.5 * noise13(cp*vec3(0.7,10.0,0.7));
    crack_depth *= abs(cr1_normal.x) * 0.6 + 0.4;
    
    traceCracks2(p,e,1.0,cp);
    vec2 cr2_normal = getNormalCracks2(cp);
    float crack_depth_2 = abs(cp.y - p.y);
    crack_depth_2 = pow(max(1.0 - crack_depth_2 * 0.4/gth, 0.0), HEIGHT_POWER) * 0.6;
    crack_depth_2 *= 0.5 + 0.5 * smoothstep(0.2,0.9, noise13(cp*vec3(12.0,1.0,12.0)));
    crack_depth_2 *= 0.5 + 0.5 * noise13(cp*vec3(1.0,20.0,1.0));
    crack_depth_2 *= abs(cr2_normal.x) * 0.6 + 0.4;
    
    traceCracks2(p,e,1.5,cp);
    float crack_depth_3 = abs(cp.y - p.y);
    crack_depth_3 = pow(max(1.0 - crack_depth_3 * 3.0/gth , 0.0), HEIGHT_POWER) * 0.3;
    crack_depth_3 *= 0.5 + 0.5 * smoothstep(0.3,0.9, noise13(cp*vec3(17.0,1.0,17.0)));
      
    vec2 c4n = noise2(p.xz*30.0) * 0.4;
    traceCracks3(p,e+c4n.xxy,cp);
    float crack_depth_4 = abs(cp.y - p.y + 2.0);
    crack_depth_4 = pow(max(1.0-crack_depth_4*0.2/gth, 0.0),3.0) * 0.15;
    crack_depth_4 *= 0.5 + 0.5 * noise13(cp*vec3(0.7,10.0,0.7));
    
    
    
    // base color
    vec3 col = toLinear(DEEP_COLOR);
    
    // bubbles    
    dir.xz += norm.xz * REFRACTION * 0.3;
    vec3 bp;
    intersectionPlane(cam+vec3(0.,0.5,0.),dir,bp);        
    col += pow(noise13(bp * 14.0),20.0) * BUBBLES_BRIGHTNESS * gth;
    intersectionPlane(cam+vec3(0.,1.,0.),dir,bp);        
    col += pow(noise13(bp * 15.0),20.0) * BUBBLES_BRIGHTNESS * gth;
    intersectionPlane(cam+vec3(0.,2.,0.),dir,bp);        
    col += pow(noise13(bp * 16.0),20.0) * BUBBLES_BRIGHTNESS * gth;
    
    // cracks color
    vec3 crc = toLinear(CRACKS_COLOR);
    vec3 crct = toLinear(CRACKS_COLOR_TOP);
    float a = 0.4 + 0.6 * smoothstep(0.2,0.8, noise13(p*0.07));
    a *= CRACKS_ALPHA;
    #ifndef LOW_END
    col = mix(col, mix(crc,crct,crack_depth_4), 
              crack_depth_4 * a);
    #endif
    col = mix(col, mix(crc,crct,crack_depth_3), 
              crack_depth_3 * a);
    col = mix(col, mix(crc,crct,crack_depth_2), 
              crack_depth_2 * a);
    col = mix(col, mix(crc,crct,crack_depth), 
              crack_depth * a);
        
    // reflection
    float fresnel = pow(max(1.0 - dot(-e,n),0.0),5.0) * 0.9 + 0.1;
    vec3 rdir = reflect(e,norm);
    
    float t_ter_r = -1.0;
    float tr = 0.0;
    for(int i=0; i<40; i++) {
        vec3 rpos = cam + rdir * tr;
        rpos.z += iTime * 5.0; // Shift terrain with camera
        float h = mapTerrain(rpos.xz);
        if(rpos.y < h) { t_ter_r = tr; break; }
        tr += max(0.5, (rpos.y - h) * 0.5);
        if(tr > 400.0) break;
    }
    
    vec3 reflection = getSkyBg(rdir);
    if (t_ter_r > 0.0) {
        vec3 tp = cam + rdir * t_ter_r;
        tp.z += iTime * 5.0;
        vec3 scam = cam; scam.z += iTime * 5.0;
        reflection = getTerrainColor(tp, rdir, scam);
    }
   
    col = mix(col,reflection,fresnel);
    
    // snow surface
    depth_f = max(depth*0.01, 1.0);
    float snow = getSnowMask(p.xz*0.1) / depth_f;
    col = mix(col,SNOW_COLOR,snow);
    return col;
}



// main
void mainImage( out vec4 fragColor, in vec2 fragCoord ) {
    vec3 bn = texture(iChannel0, fragCoord / 1024.0).xyz;
    vec2 iuv = (fragCoord + (bn.xy * 2.0 - 1.0)/3.0) / iResolution.xy;
    iuv = iuv * 2.0 - 1.0;
    vec2 uv = iuv;
    uv.x *= iResolution.x / iResolution.y;    
    float time = iTime - iTimeDelta * bn.x;  
    vec2 mouse = iMouse.xy / iResolution.xy * 4.0 - 2.0;
        
    // ray
    float xst = time * 0.3;
    vec3 ori = vec3(sin(xst)*10.0,5.0,-time*5.0);
    
    vec3 ang = vec3(cos(xst+1.0)*0.1,PI*0.1, cos(xst)*0.4);
    if(iMouse.z > 0.0) ang = vec3(0.0,clamp(2.0-iMouse.y*0.01,-0.3,PI),iMouse.x*0.01);
	mat3 rot = fromEuler(ang);
    
    vec3 dir = normalize(vec3(uv.xy,-1.5)); dir.z += length(uv) * 0.05;   
    dir = normalize(dir * rot);
             
    // raymarch terrain
    float t_ter = -1.0;
    float t_step = 0.0;
    for(int i=0; i<80; i++) {
        vec3 pos = ori + dir * t_step;
        pos.z += iTime * 5.0; // Shift terrain with camera
        float h = mapTerrain(pos.xz);
        if(pos.y < h) {
            t_ter = t_step;
            break;
        }
        t_step += max(0.2, (pos.y - h) * 0.4);
        if(t_step > 500.0) break;
    }
    
    vec3 color = getSkyBg(dir);
    
    vec3 p;
    float t_ice = -1.0;
    if(intersectionPlane(ori,dir,p)) {
        t_ice = length(p - ori);
    }
    
    if (t_ice > 0.0 && (t_ter < 0.0 || t_ice < t_ter)) {
        color = getObjectColor(p, ori, dir);
    } else if (t_ter > 0.0) {
        vec3 tp = ori + dir * t_ter;
        tp.z += iTime * 5.0;
        vec3 sori = ori; sori.z += iTime * 5.0;
        color = getTerrainColor(tp, dir, sori);
    }
    
    // post
    //color *= 1.3;
    color = pow(color,vec3(0.4545));
    
    // vignette
    float vgn = smoothstep(1.2,0.5,abs(iuv.y)) * smoothstep(1.2,0.5,abs(iuv.x));
    color *= vgn * 0.3 + 0.7;
               
	fragColor = vec4(color,1.0);
}
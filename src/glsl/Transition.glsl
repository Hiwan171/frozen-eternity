// fbmClouds is injected from common.glsl by main.js

void main() {
    vec4 texA = texture2D(tSceneA, vUv);
    vec4 texB = texture2D(tSceneB, vUv);
    
    // Sample a chunky fractal noise for the dissolve effect
    // We use a high scale to get a nice rugged burn pattern
    float noise = fbmClouds(vUv * 5.0); 
    
    // uProgress goes from 0.0 to 1.0.
    // We map the threshold from -0.2 to 1.2 to ensure the edges fully clear the screen.
    float threshold = uProgress * 1.4 - 0.2;
    
    // Smoothstep edge to create a melting border
    float edge = smoothstep(threshold - 0.1, threshold + 0.1, noise);
    
    // Incandescent orange/red border for the melt
    vec3 burnColor = vec3(1.5, 0.5, 0.1);
    float burnMask = smoothstep(threshold - 0.15, threshold, noise) - edge;
    burnMask = max(0.0, burnMask);
    
    // mix(B, A, edge): When edge is 1.0 (noise > threshold), it shows Scene A.
    // When edge is 0.0 (noise < threshold), it shows Scene B.
    vec3 finalColor = mix(texB.rgb, texA.rgb, edge);
    finalColor += burnColor * burnMask * 2.0; // Boost the glow
    
    gl_FragColor = vec4(finalColor, 1.0);
}

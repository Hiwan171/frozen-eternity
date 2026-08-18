import './style.css';
import * as THREE from 'three';
import commonShader from './glsl/common.glsl?raw';
import snowShader from './glsl/Snow.glsl?raw';
import lavaShader from './glsl/Lava.glsl?raw';
import transitionShader from './glsl/Transition.glsl?raw';

// A procedural noise texture generator for iChannel0
function createNoiseTexture(size = 1024) {
  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext('2d');
  const imgData = ctx.createImageData(size, size);
  for (let i = 0; i < imgData.data.length; i += 4) {
    imgData.data[i] = Math.random() * 255;
    imgData.data[i + 1] = Math.random() * 255;
    imgData.data[i + 2] = Math.random() * 255;
    imgData.data[i + 3] = 255;
  }
  ctx.putImageData(imgData, 0, 0);
  const texture = new THREE.CanvasTexture(canvas);
  texture.wrapS = THREE.RepeatWrapping;
  texture.wrapT = THREE.RepeatWrapping;
  texture.minFilter = THREE.LinearFilter;
  texture.magFilter = THREE.LinearFilter;
  return texture;
}

const vertexShader = `
varying vec2 vUv;
varying vec3 vOri;
varying mat3 vRot;

uniform float iTime;
uniform vec4 iMouse;
uniform float uCameraZ;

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

void main() {
    vUv = uv;
    
    // Offload camera trigonometry to the Vertex Shader
    // Combine iTime and uCameraZ for a natural, curving flight path
    float xst = iTime * 0.1 + uCameraZ * 0.05;
    vOri = vec3(sin(xst)*10.0, 5.0, -iTime*1.0 - uCameraZ);
    
    vec3 ang = vec3(cos(xst+1.0)*0.1, 3.14159265*0.1, cos(xst)*0.2);
    if(iMouse.z > 0.0) ang = vec3(0.0, clamp(2.0-iMouse.y*0.01, -0.3, 3.14159265), iMouse.x*0.01);
    
    vRot = fromEuler(ang);
    
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`;

const fragmentShaderSnow = `
uniform vec3 iResolution;
uniform float iTime;
uniform float iTimeDelta;
uniform vec4 iMouse;
uniform sampler2D iChannel0;

varying vec2 vUv;
varying vec3 vOri;
varying mat3 vRot;

${commonShader}

${snowShader}

void main() {
    mainImage(gl_FragColor, vUv * iResolution.xy);
}
`;

const fragmentShaderLava = `
uniform vec3 iResolution;
uniform float iTime;
uniform float iTimeDelta;
uniform vec4 iMouse;
uniform sampler2D iChannel0;

varying vec2 vUv;
varying vec3 vOri;
varying mat3 vRot;

${commonShader}

${lavaShader}

void main() {
    mainImageLava(gl_FragColor, vUv * iResolution.xy);
}
`;

// Render Targets
const rtA = new THREE.WebGLRenderTarget(window.innerWidth, window.innerHeight, {
  minFilter: THREE.LinearFilter,
  magFilter: THREE.LinearFilter,
  format: THREE.RGBAFormat
});
const rtB = new THREE.WebGLRenderTarget(window.innerWidth, window.innerHeight, {
  minFilter: THREE.LinearFilter,
  magFilter: THREE.LinearFilter,
  format: THREE.RGBAFormat
});

// Scenes
const sceneA = new THREE.Scene(); // Snow
const sceneB = new THREE.Scene(); // Lava
const sceneTransition = new THREE.Scene(); // Final output

const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: "high-performance" });
renderer.setSize(window.innerWidth, window.innerHeight);
// Lock pixel ratio to 1.0 to prevent massive FPS drops on high-DPI screens (Retina) and integrated GPUs
let currentPixelRatio = Math.min(window.devicePixelRatio, 1.0);
renderer.setPixelRatio(currentPixelRatio);
document.getElementById('webgl-container').appendChild(renderer.domElement);

const uniformsCommon = {
  iResolution: { value: new THREE.Vector3(window.innerWidth * currentPixelRatio, window.innerHeight * currentPixelRatio, 1) },
  iTime: { value: 0 },
  iTimeDelta: { value: 0 },
  iMouse: { value: new THREE.Vector4() },
  iChannel0: { value: createNoiseTexture(1024) }
};

const uniformsA = Object.assign({ uCameraZ: { value: 0 } }, uniformsCommon);
const uniformsB = Object.assign({ uCameraZ: { value: 0 } }, uniformsCommon);

const matA = new THREE.ShaderMaterial({ vertexShader, fragmentShader: fragmentShaderSnow, uniforms: uniformsA });
sceneA.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), matA));

const matB = new THREE.ShaderMaterial({ vertexShader, fragmentShader: fragmentShaderLava, uniforms: uniformsB });
sceneB.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), matB));

const uniformsTransition = {
  tSceneA: { value: rtA.texture },
  tSceneB: { value: rtB.texture },
  uProgress: { value: 0 },
  iChannel0: { value: uniformsCommon.iChannel0.value }
};

const fragmentShaderTransition = `
uniform sampler2D tSceneA;
uniform sampler2D tSceneB;
uniform float uProgress;
uniform sampler2D iChannel0;

varying vec2 vUv;

${commonShader}

${transitionShader}
`;

const matTransition = new THREE.ShaderMaterial({
  vertexShader: `varying vec2 vUv; void main() { vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }`,
  fragmentShader: fragmentShaderTransition,
  uniforms: uniformsTransition
});
sceneTransition.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), matTransition));

let isDragging = false;
let mouseX = 0;
let mouseY = 0;

window.addEventListener('mousedown', (e) => {
  isDragging = true;
  mouseX = e.clientX;
  mouseY = e.clientY;
  uniformsCommon.iMouse.value.z = e.clientX;
  uniformsCommon.iMouse.value.w = e.clientY;
});

window.addEventListener('mousemove', (e) => {
  if (isDragging) {
    uniformsCommon.iMouse.value.x = e.clientX;
    uniformsCommon.iMouse.value.y = window.innerHeight - e.clientY;
  }
});

window.addEventListener('mouseup', () => {
  isDragging = false;
  uniformsCommon.iMouse.value.z = -1;
  uniformsCommon.iMouse.value.w = -1;
});

let scrollProgress = 0;
// Track scroll on window for native scroll
window.addEventListener('scroll', () => {
    // Read from both documentElement and body for cross-browser reliability
    const scrollTop = window.scrollY || document.documentElement.scrollTop || document.body.scrollTop || 0;
    const scrollHeight = document.documentElement.scrollHeight || document.body.scrollHeight;
    const maxScroll = scrollHeight - window.innerHeight;
    
    if (maxScroll > 0) {
        scrollProgress = Math.max(0, Math.min(1, scrollTop / maxScroll));
    }
}, { passive: true });

window.addEventListener('resize', () => {
  renderer.setSize(window.innerWidth, window.innerHeight);
  rtA.setSize(window.innerWidth * currentPixelRatio, window.innerHeight * currentPixelRatio);
  rtB.setSize(window.innerWidth * currentPixelRatio, window.innerHeight * currentPixelRatio);
  uniformsCommon.iResolution.value.set(window.innerWidth * currentPixelRatio, window.innerHeight * currentPixelRatio, 1);
});

const clock = new THREE.Clock();

// Dynamic Resolution Scaling (DRS)
const targetFPS = 58;
const maxPixelRatio = 1.0; 
const minPixelRatio = 0.75; // Allow a light resolution drop (75%) for better fluidity
let frameCount = 0;
let lastTime = performance.now();

function animate() {
  requestAnimationFrame(animate);
  
  const now = performance.now();
  
  // Evaluate performance every 30 frames
  if (frameCount >= 30) {
    const elapsed = now - lastTime;
    const fps = (frameCount * 1000) / elapsed;
    
    let needsUpdate = false;
    if (fps < targetFPS && currentPixelRatio > minPixelRatio) {
      currentPixelRatio = Math.max(minPixelRatio, currentPixelRatio - 0.1);
      needsUpdate = true;
    } else if (fps > targetFPS + 2 && currentPixelRatio < maxPixelRatio) {
      currentPixelRatio = Math.min(maxPixelRatio, currentPixelRatio + 0.05);
      needsUpdate = true;
    }
    
    if (needsUpdate) {
      renderer.setPixelRatio(currentPixelRatio);
      rtA.setSize(window.innerWidth * currentPixelRatio, window.innerHeight * currentPixelRatio);
      rtB.setSize(window.innerWidth * currentPixelRatio, window.innerHeight * currentPixelRatio);
      uniformsCommon.iResolution.value.set(window.innerWidth * currentPixelRatio, window.innerHeight * currentPixelRatio, 1);
    }
    
    frameCount = 0;
    lastTime = now;
  }

  const delta = clock.getDelta();
  uniformsCommon.iTimeDelta.value = delta;
  uniformsCommon.iTime.value = clock.getElapsedTime();
  
  // Timeline Chapters
  let transitionProgress = 0;
  let iceCameraZ = 0;
  let lavaCameraZ = 0;
  
  if (scrollProgress <= 0.4) {
      transitionProgress = 0.0;
      iceCameraZ = scrollProgress * 150.0; // Fast movement through ice
  } else if (scrollProgress <= 0.6) {
      transitionProgress = (scrollProgress - 0.4) / 0.2; // Maps 0.4-0.6 to 0.0-1.0
      iceCameraZ = 0.4 * 150.0; // Pause ice camera
      lavaCameraZ = 0.0;
  } else {
      transitionProgress = 1.0;
      iceCameraZ = 0.4 * 150.0;
      lavaCameraZ = (scrollProgress - 0.6) * 150.0; // Fast movement through lava
  }
  
  uniformsA.uCameraZ.value = iceCameraZ;
  uniformsB.uCameraZ.value = lavaCameraZ;
  uniformsTransition.uProgress.value = transitionProgress;
  
  // Smart Culling: Only render scenes that are actually visible (or on first frame to initialize textures)
  // Disable rtA rendering when transition is complete (Lava only)
  if (transitionProgress < 1.0 || frameCount < 2) {
      renderer.setRenderTarget(rtA);
      renderer.render(sceneA, camera);
  }
  
  // Disable rtB rendering when transition is 0 (Snow only)
  if (transitionProgress > 0.0 || frameCount < 2) {
      renderer.setRenderTarget(rtB);
      renderer.render(sceneB, camera);
  }

  // Render transition to screen
  renderer.setRenderTarget(null);
  renderer.render(sceneTransition, camera);
  
  frameCount++;
}

animate();

// UI Interaction
document.addEventListener('DOMContentLoaded', () => {
  setTimeout(() => {
    document.querySelector('.loading').classList.add('hidden');
    document.querySelector('.ui-container').classList.add('visible');
  }, 1000);
});

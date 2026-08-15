import './style.css';
import * as THREE from 'three';
import commonShader from './glsl/common.glsl?raw';
import snowShader from './glsl/Snow.glsl?raw';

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
void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`;

const fragmentShader = `
uniform vec3 iResolution;
uniform float iTime;
uniform float iTimeDelta;
uniform vec4 iMouse;
uniform sampler2D iChannel0;

varying vec2 vUv;

${commonShader}

${snowShader}

void main() {
    mainImage(gl_FragColor, vUv * iResolution.xy);
}
`;

const scene = new THREE.Scene();
const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
const renderer = new THREE.WebGLRenderer({ antialias: false, alpha: false });
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
document.getElementById('webgl-container').appendChild(renderer.domElement);

const uniforms = {
  iResolution: { value: new THREE.Vector3(window.innerWidth, window.innerHeight, 1) },
  iTime: { value: 0 },
  iTimeDelta: { value: 0 },
  iMouse: { value: new THREE.Vector4() },
  iChannel0: { value: createNoiseTexture(1024) }
};

const material = new THREE.ShaderMaterial({
  vertexShader,
  fragmentShader,
  uniforms
});

const plane = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), material);
scene.add(plane);

let isDragging = false;
let mouseX = 0;
let mouseY = 0;

window.addEventListener('mousedown', (e) => {
  isDragging = true;
  mouseX = e.clientX;
  mouseY = e.clientY;
  uniforms.iMouse.value.z = e.clientX;
  uniforms.iMouse.value.w = e.clientY;
});

window.addEventListener('mousemove', (e) => {
  if (isDragging) {
    uniforms.iMouse.value.x = e.clientX;
    uniforms.iMouse.value.y = window.innerHeight - e.clientY;
  }
});

window.addEventListener('mouseup', () => {
  isDragging = false;
  uniforms.iMouse.value.z = -1;
  uniforms.iMouse.value.w = -1;
});

window.addEventListener('resize', () => {
  renderer.setSize(window.innerWidth, window.innerHeight);
  uniforms.iResolution.value.set(window.innerWidth, window.innerHeight, 1);
});

const clock = new THREE.Clock();

function animate() {
  requestAnimationFrame(animate);
  const delta = clock.getDelta();
  uniforms.iTimeDelta.value = delta;
  uniforms.iTime.value = clock.getElapsedTime();
  renderer.render(scene, camera);
}

animate();

// UI Interaction
document.addEventListener('DOMContentLoaded', () => {
  setTimeout(() => {
    document.querySelector('.loading').classList.add('hidden');
    document.querySelector('.ui-container').classList.add('visible');
  }, 1000);
});

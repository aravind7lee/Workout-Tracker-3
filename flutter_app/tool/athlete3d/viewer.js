// The 3D athlete shown during onboarding. Bundled into
// assets/athlete3d/athlete3d.js by tool/athlete3d/build.sh.
import * as THREE from 'three';
import {GLTFLoader} from 'three/examples/jsm/loaders/GLTFLoader.js';
import {RoomEnvironment} from 'three/examples/jsm/environments/RoomEnvironment.js';

const canvas = document.getElementById('stage');
const renderer = new THREE.WebGLRenderer({canvas, antialias: true, alpha: true, powerPreference: 'high-performance'});
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
const scene = new THREE.Scene();
const pmrem = new THREE.PMREMGenerator(renderer);
scene.environment = pmrem.fromScene(new RoomEnvironment(), .04).texture;
scene.environmentIntensity = .55;
const camera = new THREE.PerspectiveCamera(24, 1, 5, 2000);

// Studio light: warm key, cool fill and the brand red on the edge.
const key = new THREE.DirectionalLight(0xfff1e6, 2.1); key.position.set(-120, 220, 260); scene.add(key);
const fill = new THREE.DirectionalLight(0xdfe8ff, .55); fill.position.set(220, 90, 160); scene.add(fill);
const rim = new THREE.DirectionalLight(0xff4a2e, 2.4); rim.position.set(170, 60, -240); scene.add(rim);
const rim2 = new THREE.DirectionalLight(0xffd2b8, .9); rim2.position.set(-200, 140, -200); scene.add(rim2);

// Floor: soft contact shadow and a turntable ring.
function floorTexture() {
  const c = document.createElement('canvas'); c.width = c.height = 256;
  const g = c.getContext('2d');
  const r = g.createRadialGradient(128, 128, 0, 128, 128, 128);
  r.addColorStop(0, 'rgba(0,0,0,.62)'); r.addColorStop(.45, 'rgba(0,0,0,.3)'); r.addColorStop(1, 'rgba(0,0,0,0)');
  g.fillStyle = r; g.fillRect(0, 0, 256, 256);
  return new THREE.CanvasTexture(c);
}
const shadow = new THREE.Mesh(new THREE.PlaneGeometry(90, 90), new THREE.MeshBasicMaterial({map: floorTexture(), transparent: true, depthWrite: false}));
shadow.rotation.x = -Math.PI / 2; shadow.position.y = .2; scene.add(shadow);
const turntable = new THREE.Group(); scene.add(turntable);
const ring = new THREE.Mesh(new THREE.RingGeometry(46, 47.2, 96), new THREE.MeshBasicMaterial({color: 0xd23a26, transparent: true, opacity: .7, side: THREE.DoubleSide}));
ring.rotation.x = -Math.PI / 2; ring.position.y = .3; turntable.add(ring);
const ticks = new THREE.Group(); turntable.add(ticks);
for (let i = 0; i < 48; i++) {
  const long = i % 12 === 0;
  const t = new THREE.Mesh(new THREE.PlaneGeometry(.7, long ? 6 : 3), new THREE.MeshBasicMaterial({color: 0xffffff, transparent: true, opacity: long ? .55 : .28}));
  const a = i / 48 * Math.PI * 2;
  t.rotation.x = -Math.PI / 2; t.rotation.z = -a;
  t.position.set(Math.sin(a) * (long ? 42 : 43.5), .35, Math.cos(a) * (long ? 42 : 43.5));
  ticks.add(t);
}

const state = {gender: '', lean: 0, heavy: 0, muscular: 0, grey: 0, height: 175, zoom: 0, rest: 0};
let model = null, skeleton = null, greyUniform = {value: 0}, loadedGender = '';
let yaw = -.36, yawVelocity = 0, zoom = 0, zoomTarget = 0, spin = 0;
const shape = {}; // bone name -> current scale vector
const targets = {};

// Thickness of each bone: across the bone (y, z) and along it (x).
function boneTargets() {
  const {lean, heavy, muscular} = state;
  const female = state.gender === 'female';
  const t = (base, h, m, l) => 1 + heavy * h + muscular * m - lean * l;
  return {
    Bip01_Pelvis: [1, t(1, .3, .04, .06), t(1, .36, .04, .08)],
    Bip01_Spine: [1, t(1, .72, .06, .12), t(1, .95, .04, .16)],
    Bip01_Spine1: [1, t(1, .5, .16, .1), t(1, .62, .12, .12)],
    Bip01_Spine2: [1, t(1, .3, female ? .1 : .3, .08), t(1, .3, female ? .08 : .26, .08)],
    Bip01_Neck: [1, t(1, .3, .22, .05), t(1, .26, .16, .05)],
    Bip01_L_Clavicle: [t(1, .04, .2, .04), 1, 1], Bip01_R_Clavicle: [t(1, .04, .2, .04), 1, 1],
    Bip01_L_UpperArm: [1, t(1, .38, .48, .14), t(1, .38, .48, .14)], Bip01_R_UpperArm: [1, t(1, .38, .48, .14), t(1, .38, .48, .14)],
    Bip01_L_Forearm: [1, t(1, .2, .26, .1), t(1, .2, .26, .1)], Bip01_R_Forearm: [1, t(1, .2, .26, .1), t(1, .2, .26, .1)],
    Bip01_L_Thigh: [1, t(1, .42, .26, .14), t(1, .42, .26, .14)], Bip01_R_Thigh: [1, t(1, .42, .26, .14), t(1, .42, .26, .14)],
    Bip01_L_Calf: [1, t(1, .22, .2, .1), t(1, .22, .2, .1)], Bip01_R_Calf: [1, t(1, .22, .2, .1), t(1, .22, .2, .1)],
  };
}

// Scales each bone's own skin without moving the bones that hang from it.
const tmp = new THREE.Matrix4(), scaleMatrix = new THREE.Matrix4();
function shapedSkeletonUpdate() {
  const bones = this.bones, inverses = this.boneInverses, out = this.boneMatrices;
  for (let i = 0; i < bones.length; i++) {
    const bone = bones[i];
    tmp.multiplyMatrices(bone.matrixWorld, inverses[i]);
    const s = shape[bone.name];
    if (s) {
      scaleMatrix.makeScale(s.x, s.y, s.z);
      tmp.multiplyMatrices(bone.matrixWorld, scaleMatrix).multiply(inverses[i]);
    }
    tmp.toArray(out, i * 16);
  }
  if (this.boneTexture !== null) this.boneTexture.needsUpdate = true;
}

function pose(root) {
  const bone = n => root.getObjectByName(n);
  // Relaxed standing pose from the T-pose: arms down, a little bend.
  for (const [side, sign] of [['L', 1], ['R', -1]]) {
    const upper = bone(`Bip01_${side}_UpperArm`), fore = bone(`Bip01_${side}_Forearm`);
    if (upper) upper.rotateY(.7 * sign);
    if (fore) fore.rotateZ(.12 * sign);
  }
}

function hairShader(material, mask) {
  material.onBeforeCompile = shader => {
    shader.uniforms.grey = greyUniform;
    shader.uniforms.hairMask = {value: mask};
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', '#include <common>\nuniform float grey;\nuniform sampler2D hairMask;')
      .replace('#include <map_fragment>', `#include <map_fragment>
        {
          float hair = ${mask ? 'texture2D(hairMask, vMapUv).r' : '1.0'};
          float l = dot(diffuseColor.rgb, vec3(.3, .59, .11));
          vec3 silver = vec3(clamp(.36 + l * 2.2, 0., .76)) * vec3(1.0, .975, .94);
          diffuseColor.rgb = mix(diffuseColor.rgb, silver, grey * hair);
        }`);
  };
  material.needsUpdate = true;
}

function decode(base64) {
  const bin = atob(base64), out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out.buffer;
}

function load(gender) {
  const data = window.GRIND_ATHLETE && window.GRIND_ATHLETE[gender];
  if (!data) {
    const s = document.createElement('script');
    s.src = `${gender}.js`;
    s.onload = () => load(gender);
    s.onerror = () => post({error: 'missing ' + gender});
    document.head.appendChild(s);
    return;
  }
  new GLTFLoader().parse(decode(data.glb), '', gltf => {
    if (state.gender !== gender && state.gender !== '') return;
    if (model) scene.remove(model);
    model = gltf.scene;
    const mask = new THREE.TextureLoader().load(data.hairMask);
    mask.flipY = true;
    model.traverse(o => {
      if (o.isSkinnedMesh) {
        skeleton = o.skeleton;
        skeleton.update = shapedSkeletonUpdate;
        o.frustumCulled = false;
      }
      if (o.isMesh) {
        for (const m of [].concat(o.material)) {
          if (/opacity/.test(m.name)) hairShader(m, null);
          else if (/head/.test(m.name)) hairShader(m, mask);
          m.envMapIntensity = .8;
          if (m.normalMap) m.normalScale.set(1.1, 1.1);
        }
      }
    });
    pose(model);
    scene.add(model);
    loadedGender = gender; wake();
    spin = Math.PI * 2; // one turn to introduce the character
    post({ready: gender});
  }, e => post({error: String(e)}));
}

function zoomed() {
  post({zoom: zoomTarget});
  if (window.showZoom) window.showZoom(zoomTarget > .9);
}

function post(message) {
  const text = JSON.stringify(message);
  if (window.Athlete && window.Athlete.postMessage) window.Athlete.postMessage(text);
  else if (window.parent !== window) window.parent.postMessage({athlete3d: message}, '*');
}

// On the web the page shows its own zoom button.
let zoomButton = null;
if (new URLSearchParams(location.search).get('controls') === '1') {
  zoomButton = document.createElement('button');
  zoomButton.setAttribute('aria-label', 'Zoom in on the face');
  zoomButton.style.cssText = 'position:fixed;top:6px;right:6px;width:40px;height:40px;border:0;border-radius:20px;background:transparent;color:#9b918c;cursor:pointer;padding:8px';
  const icon = zoomed => zoomed
    ? '<svg viewBox="0 0 24 24" width="24" height="24" fill="currentColor"><path d="M15 3l2.3 2.3-2.89 2.87 1.42 1.42L18.7 6.7 21 9V3h-6zM3 9l2.3-2.3 2.87 2.89 1.42-1.42L6.7 5.3 9 3H3v6zm6 12l-2.3-2.3 2.89-2.87-1.42-1.42L5.3 17.3 3 15v6h6zm12-6l-2.3 2.3-2.87-2.89-1.42 1.42 2.89 2.87L15 21h6v-6z"/></svg>'
    : '<svg viewBox="0 0 24 24" width="24" height="24" fill="currentColor"><path d="M15.5 14h-.79l-.28-.27A6.47 6.47 0 0 0 16 9.5 6.5 6.5 0 1 0 9.5 16c1.61 0 3.09-.59 4.23-1.57l.27.28v.79l5 4.99L20.49 19l-4.99-5zm-6 0C7.01 14 5 11.99 5 9.5S7.01 5 9.5 5 14 7.01 14 9.5 11.99 14 9.5 14zm.5-7H9v2H7v1h2v2h1v-2h2V9h-2z"/></svg>';
  zoomButton.innerHTML = icon(false);
  zoomButton.addEventListener('click', () => window.athlete.toggleZoom());
  zoomButton.addEventListener('pointerdown', e => e.stopPropagation());
  window.showZoom = zoomed => { zoomButton.innerHTML = icon(zoomed); zoomButton.setAttribute('aria-label', zoomed ? 'Show the whole body' : 'Zoom in on the face'); };
  addEventListener('DOMContentLoaded', () => document.body.appendChild(zoomButton));
  if (document.body) document.body.appendChild(zoomButton);
}

window.athlete = {
  set(next) {
    wake();
    if (next.toggle) { this.toggleZoom(); return; }
    Object.assign(state, next);
    if (next.gender && next.gender !== loadedGender) load(next.gender);
    if (next.rest !== undefined && (zoomTarget === undefined || zoomTarget < .9 || next.reset)) zoomTarget = next.rest;
    const t = boneTargets();
    for (const n in t) targets[n] = new THREE.Vector3(...t[n]);
    greyTarget = state.grey;
  },
  toggleZoom() { wake(); zoomTarget = zoomTarget > .9 ? state.rest : 1; zoomed(); },
};
let greyTarget = 0;
window.addEventListener('message', e => { if (e.source === window.parent && e.data && e.data.athlete3d) window.athlete.set(e.data.athlete3d); });
// Draws only while something moves, to spare the battery.
let still = 0;
function wake() { still = 0; }

// One finger turns, two fingers zoom, a double tap moves between face and body.
const pointers = new Map(); let pinchFrom = 0, pinchZoom = 0, lastTap = 0, moved = 0, pinched = false;
canvas.addEventListener('pointerdown', e => {
  canvas.setPointerCapture(e.pointerId); pointers.set(e.pointerId, {x: e.clientX, y: e.clientY}); moved = 0;
  if (pointers.size === 2) { const [a, b] = [...pointers.values()]; pinchFrom = Math.hypot(a.x - b.x, a.y - b.y); pinchZoom = zoomTarget; pinched = true; }
  yawVelocity = 0; spin = 0; wake();
});
canvas.addEventListener('pointermove', e => {
  const p = pointers.get(e.pointerId); if (!p) return; wake();
  const dx = e.clientX - p.x; p.x = e.clientX; p.y = e.clientY; moved += Math.abs(dx);
  if (pointers.size === 1) { const turn = dx / Math.min(canvas.clientWidth, 360) * Math.PI * 1.5; yaw += turn; yawVelocity = turn * 60; }
  else if (pointers.size === 2) { const [a, b] = [...pointers.values()]; const d = Math.hypot(a.x - b.x, a.y - b.y); zoomTarget = zoom = Math.min(1, Math.max(0, pinchZoom + Math.log(d / pinchFrom) * .9)); }
});
const up = e => {
  pointers.delete(e.pointerId);
  if (pinched && pointers.size === 0) { pinched = false; zoomed(); }
  if (moved < 6 && pointers.size === 0) { const now = performance.now(); if (now - lastTap < 320) { window.athlete.toggleZoom(); lastTap = 0; } else lastTap = now; }
};
canvas.addEventListener('pointerup', up); canvas.addEventListener('pointercancel', up);
canvas.addEventListener('wheel', e => { e.preventDefault(); wake(); zoomTarget = Math.min(1, Math.max(0, zoomTarget - e.deltaY * .0015)); }, {passive: false});

function resize() {
  const w = canvas.clientWidth, h = canvas.clientHeight;
  if (canvas.width !== Math.round(w * renderer.getPixelRatio()) || canvas.height !== Math.round(h * renderer.getPixelRatio())) {
    renderer.setSize(w, h, false); camera.aspect = w / h; camera.updateProjectionMatrix();
    return true;
  }
  return false;
}

let last = performance.now(), frames = 0;
function frame(now) {
  const dt = Math.min(.05, (now - last) / 1000); last = now;
  if (resize()) wake();
  const moving = spin > 0 || pointers.size > 0 || Math.abs(yawVelocity) > .002 || Math.abs(zoomTarget - zoom) > .001 ||
    Math.abs(greyTarget - greyUniform.value) > .002 || Object.keys(targets).some(n => shape[n] && shape[n].distanceTo(targets[n]) > .001);
  if (moving) wake();
  if (still++ > 4) { requestAnimationFrame(frame); return; }
  if (spin > 0) { const step = Math.max(.02, spin * 4 * dt); spin = Math.max(0, spin - step); yaw += step; }
  else if (pointers.size === 0 && Math.abs(yawVelocity) > .001) { yaw += yawVelocity * dt; yawVelocity *= Math.pow(.04, dt); }
  zoom += (zoomTarget - zoom) * Math.min(1, dt * 7);
  greyUniform.value += (greyTarget - greyUniform.value) * Math.min(1, dt * 5);
  for (const n in targets) { (shape[n] ||= new THREE.Vector3(1, 1, 1)).lerp(targets[n], Math.min(1, dt * 7)); }
  if (model) {
    const tall = Math.min(215, Math.max(130, state.height));
    model.scale.setScalar(tall / (loadedGender === 'female' ? 168 : 180));
    model.rotation.y = yaw;
    ticks.rotation.y = yaw;
  }
  // Camera: the whole body, or the face when zoomed in.
  const height = Math.min(215, Math.max(130, state.height));
  const bodyY = 100, faceY = height - 15;
  const y = bodyY + (faceY - bodyY) * zoom;
  const fit = 1 / Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
  const span = 112 + (30 - 112) * zoom;
  const distance = Math.max(span * fit, span * fit / Math.max(.4, camera.aspect) * .62);
  camera.position.set(0, y + 6 * (1 - zoom), distance);
  camera.lookAt(0, y, 0);
  renderer.render(scene, camera);
  if (++frames === 3) post({drawn: true});
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);
window.addEventListener('resize', resize);
post({booted: true});

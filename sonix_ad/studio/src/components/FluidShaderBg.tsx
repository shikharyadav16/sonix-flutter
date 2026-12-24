import React, { useEffect, useRef } from 'react';
import * as THREE from 'three';

export interface FluidColors {
  c0: string;
  c1: string;
  c2: string;
  c3: string;
  intensity: number; // 0..1 brightness/flow
}

interface FluidShaderBgProps {
  colors: FluidColors;
  time: number; // deterministic seconds
  energy: number; // 0..1 beat/bass energy
  swirl?: number; // extra warp
}

const VERT = `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = vec4(position.xy, 0.0, 1.0);
  }
`;

// High-craft liquid domain-warped mesh shader inspired by Apple Music ambient lyrics backdrop
const FRAG = `
  precision highp float;
  varying vec2 vUv;
  uniform float uTime;
  uniform float uEnergy;
  uniform float uIntensity;
  uniform float uSwirl;
  uniform vec3 uC0;
  uniform vec3 uC1;
  uniform vec3 uC2;
  uniform vec3 uC3;

  // Smooth value noise
  vec2 hash(vec2 p) {
    p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
    return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
  }

  float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
      mix(dot(hash(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0)),
          dot(hash(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
      mix(dot(hash(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)),
          dot(hash(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x),
      u.y
    );
  }

  float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
      v += a * noise(p);
      p = rot * p * 2.02;
      a *= 0.5;
    }
    return v;
  }

  void main() {
    vec2 aspect = vec2(1920.0 / 1080.0, 1.0);
    vec2 uv = (vUv - 0.5) * aspect;
    float t = uTime * 0.24;

    // Domain warp for silky liquid flow
    vec2 q = vec2(
      fbm(uv * 1.15 + vec2(t * 0.7, -t * 0.45)),
      fbm(uv * 1.15 + vec2(5.2 - t * 0.5, 1.3 + t * 0.65))
    );
    vec2 r = vec2(
      fbm(uv * 1.35 + (2.0 + uSwirl) * q + vec2(1.7 + t * 0.35, 9.2)),
      fbm(uv * 1.35 + (2.0 + uSwirl) * q + vec2(8.3, 2.8 - t * 0.4))
    );

    float f = fbm(uv * 1.12 + r * (1.55 + 0.45 * uEnergy));
    float m1 = smoothstep(-0.32, 0.36, f + r.x * 0.62);
    float m2 = smoothstep(-0.28, 0.45, length(uv + q * 0.65) * 0.78 - f * 0.72);
    float m3 = smoothstep(0.18, 0.82, 0.5 + 0.5 * sin((uv.x * 2.5 + uv.y * 1.2 + r.y * 2.8) + t * 1.35));

    vec3 col = mix(uC0, uC1, m1);
    col = mix(col, uC2, m2 * 0.94);
    col = mix(col, uC3, m3 * 0.64 * (0.68 + 0.45 * uEnergy));

    // Gentle center lift + subtle film grain & vignette
    float vig = 1.0 - smoothstep(0.58, 1.35, length(uv * vec2(0.84, 1.0)));
    col *= (0.78 + 0.30 * vig) * (0.95 + 0.14 * uEnergy);
    col = mix(uC0 * 0.42, col, uIntensity);

    // Subtle anti-banding dither
    float grain = (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233)) + uTime) * 43758.5453) - 0.5) * 0.018;
    col += grain;

    gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
  }
`;

export const FluidShaderBg: React.FC<FluidShaderBgProps> = ({
  colors,
  time,
  energy,
  swirl = 0.0,
}) => {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const stateRef = useRef<{
    renderer: THREE.WebGLRenderer;
    scene: THREE.Scene;
    camera: THREE.OrthographicCamera;
    mat: THREE.ShaderMaterial;
  } | null>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    try {
      const renderer = new THREE.WebGLRenderer({
        canvas,
        antialias: false,
        alpha: false,
        powerPreference: 'high-performance',
        preserveDrawingBuffer: true,
      });
      // Render shader at 960x540 (smooth liquid gradients upscale identically at 4x speed!)
      renderer.setSize(960, 540, false);
      renderer.setPixelRatio(1);

      const scene = new THREE.Scene();
      const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
      const geo = new THREE.PlaneGeometry(2, 2);
      const mat = new THREE.ShaderMaterial({
        vertexShader: VERT,
        fragmentShader: FRAG,
        uniforms: {
          uTime: { value: 0 },
          uEnergy: { value: 0 },
          uIntensity: { value: 1 },
          uSwirl: { value: 0 },
          uC0: { value: new THREE.Color(colors.c0) },
          uC1: { value: new THREE.Color(colors.c1) },
          uC2: { value: new THREE.Color(colors.c2) },
          uC3: { value: new THREE.Color(colors.c3) },
        },
        depthWrite: false,
        depthTest: false,
      });
      const mesh = new THREE.Mesh(geo, mat);
      scene.add(mesh);

      stateRef.current = { renderer, scene, camera, mat };
      mat.uniforms.uTime.value = time;
      mat.uniforms.uEnergy.value = energy;
      mat.uniforms.uIntensity.value = colors.intensity;
      mat.uniforms.uSwirl.value = swirl;
      mat.uniforms.uC0.value.set(colors.c0);
      mat.uniforms.uC1.value.set(colors.c1);
      mat.uniforms.uC2.value.set(colors.c2);
      mat.uniforms.uC3.value.set(colors.c3);
      renderer.render(scene, camera);
      return () => {
        geo.dispose();
        mat.dispose();
        renderer.dispose();
        stateRef.current = null;
      };
    } catch {
      stateRef.current = null;
    }
  }, []);

  // Deterministic synchronous frame render on every frame update
  useEffect(() => {
    const s = stateRef.current;
    if (!s) return;
    s.mat.uniforms.uTime.value = time;
    s.mat.uniforms.uEnergy.value = energy;
    s.mat.uniforms.uIntensity.value = colors.intensity;
    s.mat.uniforms.uSwirl.value = swirl;
    s.mat.uniforms.uC0.value.set(colors.c0);
    s.mat.uniforms.uC1.value.set(colors.c1);
    s.mat.uniforms.uC2.value.set(colors.c2);
    s.mat.uniforms.uC3.value.set(colors.c3);
    s.renderer.render(s.scene, s.camera);
  }, [time, energy, swirl, colors.c0, colors.c1, colors.c2, colors.c3, colors.intensity]);

  return (
    <canvas
      ref={canvasRef}
      style={{
        position: 'absolute',
        inset: 0,
        width: '100%',
        height: '100%',
        display: 'block',
        background: `radial-gradient(circle at 30% 35%, ${colors.c2}, ${colors.c1} 45%, ${colors.c0} 90%)`,
      }}
    />
  );
};

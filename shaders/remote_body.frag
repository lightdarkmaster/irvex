#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec2 uTilt;
uniform float uFinish;    // 0 = brushed aluminum, 1 = matte black
uniform float uIntensity; // 0..1 additive strength

out vec4 fragColor;

void main() {
    vec2 uv = FlutterFragCoord().xy / uSize;
    float aspect = uSize.y / uSize.x;
    vec2 p = vec2(uv.x, uv.y * aspect);

    // Single light source from the top-left; tilting the phone shifts the
    // reflection slightly across the body.
    vec2 light = vec2(0.20 + uTilt.x * 0.16, 0.10 + uTilt.y * 0.10);
    float d = distance(p, vec2(light.x, light.y * aspect));
    float sheen = smoothstep(0.62, 0.0, d);

    // Anisotropic brushed grain: crisp lines on aluminum, softer on matte.
    float angle = mix(0.35, 2.40, uFinish);
    vec2 dir = vec2(cos(angle), sin(angle));
    float along = dot(uv, dir);
    float across = dot(uv, vec2(-dir.y, dir.x));
    float streak = sin(across * mix(420.0, 140.0, uFinish) + sin(along * 38.0) * 0.7);
    float grain = streak * 0.5 + 0.5;
    float grainAmt = mix(0.085, 0.028, uFinish);

    // A pair of diagonal moving reflection bands.
    float bandCoord = uv.x * 0.75 + uv.y * 0.65 - 0.18
        - uTilt.x * 0.18 - uTilt.y * 0.10;
    float band = smoothstep(0.075, 0.0, abs(bandCoord));
    float band2 = smoothstep(0.018, 0.0, abs(bandCoord - 0.13)) * 0.45;

    vec3 col = vec3(0.0);
    col += vec3(0.82, 0.88, 1.0) * (sheen * mix(0.17, 0.06, uFinish));
    col += vec3(0.72, 0.78, 0.90) * (grain * grainAmt);
    col += vec3(0.86, 0.92, 1.0) * ((band + band2) * mix(0.085, 0.035, uFinish));

    // Warm bounce from the bottom-right keeps the dark body from going flat.
    float bounce = smoothstep(0.75, 1.0, uv.x) * smoothstep(0.65, 1.0, uv.y);
    col += vec3(1.0, 0.55, 0.35) * bounce * 0.018;

    fragColor = vec4(col * uIntensity, 1.0);
}

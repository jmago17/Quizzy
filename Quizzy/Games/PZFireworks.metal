// Fuegos artificiales (2026-12-26). Pasadas de `PZFireworks.swift`:
//  1. fwTrail + fwStar: lo pintado se va apagando y encima van las estrellas de este fotograma → estelas de luz continuas.
//  2. fwBlur (×4, a un cuarto de tamaño): resplandor.
//  3. fwComposite: estelas + resplandor sobre un velo de noche, a la ventana transparente.
#include <metal_stdlib>
using namespace metal;

struct FWStar { float2 from; float2 to; float4 color; float radius; };
struct FWUniforms { float2 size; float fade; float veil; };
struct FWStarOut { float4 position [[position]]; float2 point; float2 from [[flat]]; float2 to [[flat]]; float4 color [[flat]]; float radius [[flat]]; };
struct FWScreenOut { float4 position [[position]]; float2 uv; };

// Cada estrella es el trazo entre donde estaba y donde está (en puntos): a 60 Hz un punto suelto dejaría una línea de puntos.
vertex FWStarOut fwStarVertex(uint v [[vertex_id]], uint i [[instance_id]],
                              constant FWStar *stars [[buffer(0)]], constant FWUniforms &u [[buffer(1)]]) {
    FWStar s = stars[i];
    float2 d = s.to - s.from;
    float len = length(d);
    float2 along = len > 0.001 ? d / len : float2(1, 0), side = float2(-along.y, along.x);
    float2 corner = float2((v & 1) ? 1.0 : -1.0, (v & 2) ? 1.0 : -1.0);
    float2 p = (corner.x > 0 ? s.to : s.from) + (along * corner.x + side * corner.y) * s.radius;
    float2 ndc = p / u.size * 2.0 - 1.0;
    return { float4(ndc.x, -ndc.y, 0, 1), p, s.from, s.to, s.color, s.radius };
}

fragment float4 fwStarFragment(FWStarOut in [[stage_in]]) {
    float2 d = in.to - in.from, q = in.point - in.from;
    float t = clamp(dot(q, d) / max(dot(d, d), 1e-4), 0.0, 1.0);
    float r = length(q - d * t) / in.radius;
    return float4(in.color.rgb * (exp(-r * r * 5.0) * smoothstep(1.0, 0.8, r)), 1);
}

vertex FWScreenOut fwScreenVertex(uint v [[vertex_id]]) {
    float2 uv = float2((v << 1) & 2, v & 2);
    return { float4(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, 0, 1), uv };
}

constexpr sampler fwLinear(filter::linear, address::clamp_to_edge);

fragment float4 fwTrailFragment(FWScreenOut in [[stage_in]], texture2d<float> last [[texture(0)]], constant FWUniforms &u [[buffer(1)]]) {
    // La resta evita que quede un rastro tenue que nunca llega a cero.
    return float4(max(last.sample(fwLinear, in.uv).rgb * u.fade - 0.0015, 0.0), 1);
}

fragment float4 fwBlurFragment(FWScreenOut in [[stage_in]], texture2d<float> src [[texture(0)]], constant float2 &dir [[buffer(0)]]) {
    const float w[5] = { 0.227, 0.1946, 0.1216, 0.0541, 0.0162 };
    float2 px = dir / float2(src.get_width(), src.get_height());
    float3 c = src.sample(fwLinear, in.uv).rgb * w[0];
    for (int i = 1; i < 5; i++) {
        c += (src.sample(fwLinear, in.uv + px * i).rgb + src.sample(fwLinear, in.uv - px * i).rgb) * w[i];
    }
    return float4(c, 1);
}

fragment float4 fwCompositeFragment(FWScreenOut in [[stage_in]], texture2d<float> trail [[texture(0)]],
                                    texture2d<float> glow [[texture(1)]], constant FWUniforms &u [[buffer(1)]]) {
    float3 c = trail.sample(fwLinear, in.uv).rgb + glow.sample(fwLinear, in.uv).rgb * 1.1;
    c = 1.0 - exp(-c * 1.35);                                   // lo muy brillante tiende a blanco, como en una foto
    float light = max(c.r, max(c.g, c.b));
    // El velo oscurece arriba, donde estallan, y deja legible la hoja de resultado.
    float veil = u.veil * mix(1.0, 0.25, smoothstep(0.35, 0.75, in.uv.y));
    return float4(c, 1.0 - (1.0 - light) * (1.0 - veil));       // alfa premultiplicado
}

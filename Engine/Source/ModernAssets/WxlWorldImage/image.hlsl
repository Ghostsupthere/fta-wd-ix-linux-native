// World image passes for Direct3D 9 (ps_3_0): SMAA 1x and sharpening. Compiled offline by
// tools/build-world-image-shaders.py with one of EDGE, WEIGHT, NEIGHBOR, EXTRACT, BLUR, FINAL or COLOR defined.
// c0 = source metrics (1/w, 1/h, w, h), or the blur step; c1 = (1/target w, 1/target h, target x, target y);
// c2 = (sharpen, bloom intensity, bloom threshold, 0), or the colour constants (see COLOR).

sampler2D t0 : register(s0);
sampler2D t1 : register(s1);
sampler2D t2 : register(s2);
float4 imageParams[4] : register(c0);
#define SAMPLE(t,uv) tex2Dlod(t,float4(uv,0.0,0.0))

#if defined(EDGE) || defined(WEIGHT) || defined(NEIGHBOR)
#define SMAA_HLSL_3
#define SMAA_PRESET_HIGH
#define SMAA_RT_METRICS imageParams[0]
#define SMAA_AREATEX_SELECT(sample) sample.rg
#define SMAA_SEARCHTEX_SELECT(sample) sample.r
#include "SMAA.hlsl"
#endif

#if defined(FINAL)
// AMD FidelityFX CAS 1.20190610, sharpen-only, green-channel fast path (CAS-LICENSE.txt).
float3 decodeColor(float3 s) { return s * (s * (s * .305306011 + .682171111) + .012522878); }
float3 encodeColor(float3 s)
{
    s = saturate(s);
    float3 nonlinear = 1.055 * pow(max(s, .000001), 1.0 / 2.4) - .055;
    return lerp(12.92 * s, nonlinear, step(.0031308, s));
}
float3 sharpen(float2 uv, float3 original)
{
    float2 dx = float2(imageParams[0].x, 0.0), dy = float2(0.0, imageParams[0].y);
    float3 a = decodeColor(SAMPLE(t0, uv - dy).rgb), b = decodeColor(SAMPLE(t0, uv - dx).rgb);
    float3 d = decodeColor(SAMPLE(t0, uv + dx).rgb), e = decodeColor(SAMPLE(t0, uv + dy).rgb);
    float3 center = decodeColor(original);
    float lo = min(center.g, min(min(a.g, b.g), min(d.g, e.g)));
    float hi = max(center.g, max(max(a.g, b.g), max(d.g, e.g)));
    float w = -sqrt(saturate(min(lo, 1.0 - hi) / max(hi, .00001))) / lerp(8.0, 5.0, imageParams[2].x);
    float3 enhanced = saturate((center + w * (a + b + d + e)) / (1.0 + 4.0 * w));
    // Apply only the sharpening delta, so flat colours survive the transfer approximation exactly.
    return saturate(original + encodeColor(enhanced) - encodeColor(center));
}
#endif

float4 main(float2 position : VPOS) : COLOR0
{
    float2 uv = (position + .5 - imageParams[1].zw) * imageParams[1].xy;
#if defined(EDGE)
    float4 delta[3];
    SMAAEdgeDetectionVS(uv, delta);
    return float4(SMAALumaEdgeDetectionPS(uv, delta, t0), 0.0, 0.0);
#elif defined(WEIGHT)
    float4 delta[3];
    float2 coord;
    SMAABlendingWeightCalculationVS(uv, coord, delta);
    return SMAABlendingWeightCalculationPS(uv, coord, delta, t0, t1, t2, float4(0.0, 0.0, 0.0, 0.0));
#elif defined(NEIGHBOR)
    float4 delta;
    SMAANeighborhoodBlendingVS(uv, delta);
    return SMAANeighborhoodBlendingPS(uv, delta, t0, t1);
#elif defined(EXTRACT)
    // Four bilinear taps cover the footprint when reducing the scene.
    float2 o = .25 * imageParams[1].xy;
    float3 color = (SAMPLE(t0, uv - o).rgb + SAMPLE(t0, uv + o).rgb + SAMPLE(t0, uv + float2(o.x, -o.y)).rgb +
                    SAMPLE(t0, uv + float2(-o.x, o.y)).rgb) * .25;
    float brightness = max(color.r, max(color.g, color.b));
    return float4(color * max(brightness - imageParams[2].z, 0.0) / max(brightness, .00001), 1.0);
#elif defined(BLUR)
    float2 stepUV = imageParams[0].xy;
    return .227027027 * SAMPLE(t0, uv) +
        .316216216 * (SAMPLE(t0, uv + 1.384615385 * stepUV) + SAMPLE(t0, uv - 1.384615385 * stepUV)) +
        .070270270 * (SAMPLE(t0, uv + 3.230769231 * stepUV) + SAMPLE(t0, uv - 3.230769231 * stepUV));
#elif defined(COLOR)
    // c2 = white balance bias (rgb), c3 = (contrast, vibrance, vignette, 0). White and black stay fixed.
    float3 color = SAMPLE(t0, uv).rgb;
    float3 graded = color + 4.0 * color * (1.0 - color) * imageParams[2].rgb;
    graded += (graded - 0.5) * (1.0 - abs(2.0 * graded - 1.0)) * imageParams[3].x;
    float spread = saturate(max(graded.r, max(graded.g, graded.b)) - min(graded.r, min(graded.g, graded.b)));
    float luma = dot(graded, float3(0.2126, 0.7152, 0.0722));
    graded += (graded - luma) * imageParams[3].y * (1.0 - spread);
    float2 radial = (uv - .5) * imageParams[0].zw;
    radial *= 2.0 / length(imageParams[0].zw);
    graded *= 1.0 - 0.65 * imageParams[3].z * smoothstep(0.20, 1.0, dot(radial, radial));
    return float4(saturate(graded), 1.0);
#else
    float3 color = SAMPLE(t0, uv).rgb;
    if (imageParams[2].x > 0.0) color = sharpen(uv, color);
    if (imageParams[2].y > 0.0) color += (1.0 - color) * SAMPLE(t1, uv).rgb * imageParams[2].y;
    return float4(saturate(color), 1.0);
#endif
}

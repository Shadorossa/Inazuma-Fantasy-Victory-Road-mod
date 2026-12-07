// shadow_ss.pfxo: the world sun shadow resolved in screen space (written into RT_PreShading), ported from the
// retail program (7132 bytes, 0x7959CCAA) with its bindings, buffers and signature, and a filtered shadow test.
// FILTER_TEXELS 0 = the retail single test; 2, 4, 6 = shadow texels read per side: a bilinear-weighted box
// (2, 4 or 6 texels, (FILTER_TEXELS / 2)^2 GatherRed). Output: x, y, z = shadow (1 = in shadow), w = the retail
// linear depth term.

#ifndef FILTER_TEXELS
#define FILTER_TEXELS 4
#endif
// the box reaches FILTER_RADIUS texels left of the lookup's texel and FILTER_RADIUS + 1 right of it
#define FILTER_RADIUS (FILTER_TEXELS / 2 - 1)
// view-space push along the surface normal before the lookup (retail 0.1)
#ifndef NORMAL_OFFSET
#define NORMAL_OFFSET 0.1
#endif
// scale of the retail slope bias and of its cap (retail 1): a wider filter reaches texels farther away
#ifndef SLOPE_SCALE
#define SLOPE_SCALE 1.0
#endif

cbuffer CBUSE_UB_CAMERA_IDX : register(b5)
{
    float3 u_eyePos;
    float4 u_eyeDir;
    float3 u_eyeUpDir;
    float4 u_eyeNearFarInvAspect;
    row_major float4x4 u_eyeMtxWV;
    row_major float4x4 u_eyeMtxVP;
    row_major float4x4 u_eyeMtxWP;
    row_major float4x4 u_eyeMtxVW;
    row_major float4x4 u_eyeMtxPV;
    row_major float4x4 u_eyeMtxPW;
    row_major float3x4 u_mtxEyeSphere;
    float4 u_shadowSampleParams;
    float4 u_degeneracyParam;
    float4 u_pointLightRWParam;
    float4 u_shadowCascadeMinMax[3];
    float3 u_RayleighColorP20;
    float3 u_RayleighColorP10;
    float3 u_RayleighColorO00;
    float3 u_RayleighColorM10;
    float3 u_RayleighColorM20;
    float3 u_HeightRayleighColor;
    float3 u_MieColorP20;
    float3 u_MieColorO00;
    float3 u_MieColorM20;
    float4 u_fogWorldParam0;
    float4 u_fogWorldParam1;
    float4 u_fogHeightParam0;
    float4 u_fogHeightParam1;
    float4 u_RayleighBandRatio;
};

cbuffer CBUSE_UB_USER_DATA02_IDX : register(b12)
{
    float4 u_vShadowDir;
    float4 u_shadowMapSizeParam;      // xy = shadow map size, zw = one texel
    float4 u_shadowMapBiasParam;      // x = constant bias, y = slope scale, z = slope cap
    float4 u_shardingNearFar;
    float4 u_shardingMapSizeParam;
    float4 u_cascadeMinMax[3];
    row_major float4x4 u_mtxVWtoShadowWP[3];
    row_major float4x4 u_shadowPWtoMtxWV[3];
};

SamplerState in_texDepthSampler : register(s0);
SamplerState in_texShadowDepthSampler : register(s1);
Texture2D<float4> in_texDepth : register(t0);
Texture2DArray<float4> in_texShadowDepth : register(t1);

struct PSIn
{
    float4 pos : SV_Position;
    float4 color : COLOR0;
    float2 uv : TEXCOORD0;
};

// a screen / shadow-map uv and its depth back to the space the matrix leads to
float3 Unproject(float4x4 m, float2 uv, float depth)
{
    float4 p = mul(m, float4(uv * float2(2.0, -2.0) + float2(-1.0, 1.0), depth, 1.0));
    return p.xyz / p.w;
}

float ShadowDepth(float2 uv, float slice)
{
    return in_texShadowDepth.SampleLevel(in_texShadowDepthSampler, float3(uv, slice), 0.0).r;
}

// weight of texel column / row k of the filter box: the two outer ones share the bilinear fraction
float BoxWeight(int k, float f)
{
    return k == -FILTER_RADIUS ? 1.0 - f : (k == FILTER_RADIUS + 1 ? f : 1.0);
}

// fraction of the filter box lit at receiver depth z (a texel lights when its stored depth is >= z, as retail)
float LitFraction(float2 uv, float slice, float z, float centreDepth)
{
#if FILTER_TEXELS == 0
    return centreDepth - z >= 0.0 ? 1.0 : 0.0;
#else
    float2 texel = u_shadowMapSizeParam.zw;
    float2 tc = uv * u_shadowMapSizeParam.xy - 0.5;
    float2 base = floor(tc);
    float2 f = tc - base;
    float lit = 0.0;
    [unroll] for (int j = -FILTER_RADIUS; j <= FILTER_RADIUS + 1; j += 2)
    {
        [unroll] for (int i = -FILTER_RADIUS; i <= FILTER_RADIUS + 1; i += 2)
        {
            // the corner shared by texels (i, j) and (i + 1, j + 1): w = (i, j), z = (i + 1, j), x = (i, j + 1), y = (i + 1, j + 1)
            float4 g = in_texShadowDepth.GatherRed(in_texShadowDepthSampler, float3((base + float2(i, j) + 1.0) * texel, slice));
            float4 l = step(z, g);
            float wx0 = BoxWeight(i, f.x), wx1 = BoxWeight(i + 1, f.x);
            float wy0 = BoxWeight(j, f.y), wy1 = BoxWeight(j + 1, f.y);
            lit += l.w * wx0 * wy0 + l.z * wx1 * wy0 + l.x * wx0 * wy1 + l.y * wx1 * wy1;
        }
    }
    float side = 2.0 * FILTER_RADIUS + 1.0;
    return lit / (side * side);
#endif
}

float4 main(PSIn i) : SV_Target
{
    float depth = in_texDepth.SampleLevel(in_texDepthSampler, i.uv, 0.0).r;
    float3 P = Unproject(u_eyeMtxPV, i.uv, depth);
    float3 n = normalize(cross(ddy_coarse(P), ddx_coarse(P)));
    P += n * NORMAL_OFFSET;
    float linearTerm = (-P.z - u_shardingNearFar.x) * u_shardingNearFar.z;

    // cascade = how many cascades end before this depth; past the last one the pixel is lit
    int cascade = 3;
    [loop] for (int c = 0; c < 3; c++)
    {
        if (u_cascadeMinMax[c].y >= -P.z)
            cascade--;
    }
    if (cascade >= 3)
        return float4(0.0, 0.0, 0.0, linearTerm);

    float4 s = mul(u_mtxVWtoShadowWP[cascade], float4(P, 1.0));
    float3 sc = float3(float2(s.w + s.x, s.w - s.y) * 0.5, s.z) / s.w;
    float slice = (float)cascade;
    float2 texel = u_shadowMapSizeParam.zw;

    // the caster's surface under the lookup, from three neighbouring shadow texels
    float d0 = ShadowDepth(sc.xy, slice);
    float2 uv1 = sc.xy + float2(0.0, texel.y);
    float2 uv2 = sc.xy + float2(texel.x, 0.0);
    float3 V0 = Unproject(u_shadowPWtoMtxWV[cascade], sc.xy, d0);
    float3 V1 = Unproject(u_shadowPWtoMtxWV[cascade], uv1, ShadowDepth(uv1, slice));
    float3 V2 = Unproject(u_shadowPWtoMtxWV[cascade], uv2, ShadowDepth(uv2, slice));
    float3 cn = normalize(cross(V1 - V0, V2 - V0));

    // retail adaptive bias: distance to the texel centre over the caster's slope toward the light
    float2 centre = trunc(sc.xy * u_shadowMapSizeParam.xy) * texel + 0.5 * texel;
    float2 toCentre = sc.xy + max(abs(centre - sc.xy), 0.1 * texel);
    float dist = length(Unproject(u_shadowPWtoMtxWV[cascade], toCentre, sc.z) - P);
    float ndl = dot(u_vShadowDir.xyz, cn);
    float3 tangent = normalize(cn - u_vShadowDir.xyz * ndl);
    float slope = dist / ndl * dot(cn, tangent) * u_shadowMapBiasParam.y;
    float bias = min(max(slope * SLOPE_SCALE, 0.0), u_shadowMapBiasParam.z * SLOPE_SCALE) + u_shadowMapBiasParam.x;

    float4 pb = float4(P + u_vShadowDir.xyz * bias, 1.0);
    float z = dot(u_mtxVWtoShadowWP[cascade][2], pb) / dot(u_mtxVWtoShadowWP[cascade][3], pb);
    float shadow = 1.0 - LitFraction(sc.xy, slice, z, d0);
    return float4(shadow, shadow, shadow, linearTerm);
}

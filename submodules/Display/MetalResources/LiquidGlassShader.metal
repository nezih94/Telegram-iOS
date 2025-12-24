#include <metal_stdlib>
using namespace metal;

struct VertexIn {
    float4 position [[attribute(0)]];
    float2 textureCoordinate [[attribute(1)]];
};

struct VertexOut {
    float4 position [[position]];
    float2 textureCoordinate;
};

struct Uniforms {
    float2 size;
    float2 offset;
    float2 textureSize;
    float4 cornerRadii;
    float refractionHeight;
    float refractionAmount;
    float depthEffect;
    float chromaticAberration;
    float highlightAngle;
    float highlightFalloff;
    float highlightIntensity;
};

vertex VertexOut vertex_passthrough(uint vertexID [[vertex_id]],
                                    constant VertexIn *vertices [[buffer(0)]]) {
    VertexOut out;
    out.position = vertices[vertexID].position;
    out.textureCoordinate = vertices[vertexID].textureCoordinate;
    return out;
}




float radiusAt(float2 coord, float4 radii) {
    if (coord.x >= 0.0) {
        if (coord.y <= 0.0) return radii.y;

        else return radii.z;

    } else {
        if (coord.y <= 0.0) return radii.x;

        else return radii.w;

    }
}

float sdRoundedRect(float2 coord, float2 halfSize, float radius) {
    float2 cornerCoord = abs(coord) - (halfSize - float2(radius));
    float outside = length(max(cornerCoord, 0.0)) - radius;
    float inside = min(max(cornerCoord.x, cornerCoord.y), 0.0);
    return outside + inside;
}

float2 gradSdRoundedRect(float2 coord, float2 halfSize, float radius) {
    float2 cornerCoord = abs(coord) - (halfSize - float2(radius));
    if (cornerCoord.x >= 0.0 || cornerCoord.y >= 0.0) {
        return sign(coord) * normalize(max(cornerCoord, 0.0));
    } else {
        float gradX = step(cornerCoord.y, cornerCoord.x);
        return sign(coord) * float2(gradX, 1.0 - gradX);
    }
}

float circleMap(float x) {
    return 1.0 - sqrt(1.0 - x * x);
}




fragment half4 fragment_liquid_glass(VertexOut in [[stage_in]],
                                     texture2d<half> inputTexture [[texture(0)]],
                                     constant Uniforms &uniforms [[buffer(0)]]) {
    constexpr sampler textureSampler(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
    
    float2 textureSize = uniforms.textureSize;
    float2 pixelCoord = in.textureCoordinate * textureSize;
    
    float2 halfSize = uniforms.size * 0.5;
    
    float2 coord = pixelCoord;
    float2 centeredCoord = (coord + uniforms.offset) - halfSize;
    
    float radius = radiusAt(coord, uniforms.cornerRadii);
    float sd = sdRoundedRect(centeredCoord, halfSize, radius);
    
    if (-sd >= uniforms.refractionHeight) {
        return inputTexture.sample(textureSampler, coord / textureSize);
    }
    
    sd = min(sd, 0.0);
    
    float d = circleMap(1.0 - -sd / uniforms.refractionHeight) * uniforms.refractionAmount;
    float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
    float2 grad = normalize(gradSdRoundedRect(centeredCoord, halfSize, gradRadius) + uniforms.depthEffect * normalize(centeredCoord));
    
    float2 refractedCoord = coord + d * grad;
    float dispersionIntensity = uniforms.chromaticAberration * ((centeredCoord.x * centeredCoord.y) / (halfSize.x * halfSize.y));
    float2 dispersedCoord = d * grad * dispersionIntensity;
    
    half4 color = half4(0.0);
    
    half4 red = inputTexture.sample(textureSampler, (refractedCoord + dispersedCoord) / textureSize);
    color.r += red.r / 3.5;
    color.a += red.a / 7.0;
    
    half4 orange = inputTexture.sample(textureSampler, (refractedCoord + dispersedCoord * (2.0 / 3.0)) / textureSize);
    color.r += orange.r / 3.5;
    color.g += orange.g / 7.0;
    color.a += orange.a / 7.0;
    
    half4 yellow = inputTexture.sample(textureSampler, (refractedCoord + dispersedCoord * (1.0 / 3.0)) / textureSize);
    color.r += yellow.r / 3.5;
    color.g += yellow.g / 3.5;
    color.a += yellow.a / 7.0;
    
    half4 green = inputTexture.sample(textureSampler, refractedCoord / textureSize);
    color.g += green.g / 3.5;
    color.a += green.a / 7.0;
    
    half4 cyan = inputTexture.sample(textureSampler, (refractedCoord - dispersedCoord * (1.0 / 3.0)) / textureSize);
    color.g += cyan.g / 3.5;
    color.b += cyan.b / 3.0;
    color.a += cyan.a / 7.0;
    
    half4 blue = inputTexture.sample(textureSampler, (refractedCoord - dispersedCoord * (2.0 / 3.0)) / textureSize);
    color.b += blue.b / 3.0;
    color.a += blue.a / 7.0;
    
    half4 purple = inputTexture.sample(textureSampler, (refractedCoord - dispersedCoord) / textureSize);
    color.r += purple.r / 7.0;
    color.b += purple.b / 3.0;
    color.a += purple.a / 7.0;
    
    return color;
}

fragment half4 fragment_highlight(VertexOut in [[stage_in]],
                                  constant Uniforms &uniforms [[buffer(0)]]) {
    float2 textureSize = uniforms.textureSize;
    float2 pixelCoord = in.textureCoordinate * textureSize;
    
    float2 halfSize = uniforms.size * 0.5;
    


    float2 coord = pixelCoord;
    float2 centeredCoord = (coord + uniforms.offset) - halfSize;
    


    float radius = radiusAt(centeredCoord, uniforms.cornerRadii);
    


    float sd = sdRoundedRect(centeredCoord, halfSize, radius);

    float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
    


    float borderMask = smoothstep(-radius * 0.5, 0.0, sd);
    


    float2 gradRaw = normalize(gradSdRoundedRect(centeredCoord, halfSize, gradRadius) + uniforms.depthEffect * normalize(centeredCoord));
    float2 grad = gradRaw * borderMask;
    
    float angle = uniforms.highlightAngle;
    float2 normal = float2(cos(angle), sin(angle));
    


    float d = dot(grad, normal);
    float intensity = pow(abs(d), uniforms.highlightFalloff);
    float t = step(0.0, d);

    


    float globalIntensity = uniforms.highlightIntensity;
    return half4(t * intensity, t * intensity, t * intensity, intensity) * globalIntensity;
}

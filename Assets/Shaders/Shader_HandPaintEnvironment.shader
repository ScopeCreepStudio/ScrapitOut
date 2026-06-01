Shader "Custom/HandPainted/SoftBrushLitURP"
{
    Properties
    {
        _BaseMap ("Base Color", 2D) = "white" {}
        _BaseColor ("Base Tint", Color) = (1,1,1,1)

        _NormalMap ("Normal Map", 2D) = "bump" {}
        _NormalScale ("Normal Scale", Range(0,2)) = 1
        _OcclusionMap ("Ambient Occlusion", 2D) = "white" {}
        _OcclusionStrength ("AO Strength", Range(0,1)) = 1
        _MetallicMap ("Metallic Map", 2D) = "black" {}
        _MetallicStrength ("Metallic Strength", Range(0,1)) = 1
        _RoughnessMap ("Roughness Map", 2D) = "white" {}
        _RoughnessStrength ("Roughness Strength", Range(0,1)) = 1
        _HeightMap ("Height Map", 2D) = "black" {}
        _HeightScale ("Height Scale", Range(0,0.1)) = 0.02

        _BrushTex ("Brush Stroke Texture", 2D) = "white" {}
        _BrushScale ("Brush Scale", Float) = 2.5
        _BrushStrength ("Brush Strength", Range(0,1)) = 0.35

        _ShadowColor ("Shadow Tint", Color) = (0.70,0.62,0.52,1)
        _ShadowStrength ("Shadow Strength", Range(0,1)) = 0.45
        _ShadowSteps ("Shadow Steps", Range(2,8)) = 4
        _LightWrap ("Main Light Wrap", Range(0,1)) = 0.35

        _HighlightColor ("Highlight Tint", Color) = (1.12,1.06,0.95,1)

        _AdditionalLightStrength ("Additional Light Strength", Range(0,8)) = 4
        _AdditionalLightWrap ("Additional Light Wrap", Range(0,1)) = 0.9
        _AdditionalLightSoftness ("Additional Light Softness", Range(0,1)) = 0.2
        _AdditionalLightTintStrength ("Additional Light Tint Strength", Range(0,1)) = 0.85
        _AdditionalBrushInfluence ("Additional Light Brush Influence", Range(0,1)) = 0.55
        _AdditionalLightCenterBoost ("Additional Light Center Boost", Range(0,2)) = 0.7

        _OutlineColor ("Outline Color", Color) = (0.9,0.95,1,1)
        _OutlineWidth ("Outline Width", Range(0,0.1)) = 0.012
        _OutlineErosion ("Outline Erosion", Range(0,1)) = 0.55
        _OutlineBrushScale ("Outline Brush Scale", Float) = 2.5
    }

    SubShader
    {
        Tags
        {
            "RenderPipeline"="UniversalPipeline"
            "RenderType"="Opaque"
            "Queue"="Geometry"
        }

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            Cull Back
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _ADDITIONAL_LIGHT_SHADOWS

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 tangentOS : TANGENT;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS : TEXCOORD1;
                float3 tangentWS : TEXCOORD2;
                float3 bitangentWS : TEXCOORD3;
                float2 uv : TEXCOORD4;
                float4 shadowCoord : TEXCOORD5;
            };

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);

            TEXTURE2D(_OcclusionMap);
            SAMPLER(sampler_OcclusionMap);

            TEXTURE2D(_MetallicMap);
            SAMPLER(sampler_MetallicMap);

            TEXTURE2D(_RoughnessMap);
            SAMPLER(sampler_RoughnessMap);

            TEXTURE2D(_HeightMap);
            SAMPLER(sampler_HeightMap);

            TEXTURE2D(_BrushTex);
            SAMPLER(sampler_BrushTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _BaseColor;
                float4 _NormalMap_ST;
                float4 _OcclusionMap_ST;
                float4 _MetallicMap_ST;
                float4 _RoughnessMap_ST;
                float4 _HeightMap_ST;
                float4 _ShadowColor;
                float4 _HighlightColor;

                float _NormalScale;
                float _OcclusionStrength;
                float _MetallicStrength;
                float _RoughnessStrength;
                float _HeightScale;

                float _BrushScale;
                float _BrushStrength;
                float _ShadowStrength;
                float _ShadowSteps;
                float _LightWrap;

                float _AdditionalLightStrength;
                float _AdditionalLightWrap;
                float _AdditionalLightSoftness;
                float _AdditionalLightTintStrength;
                float _AdditionalBrushInfluence;
                float _AdditionalLightCenterBoost;

                float4 _OutlineColor;
                float _OutlineWidth;
                float _OutlineErosion;
                float _OutlineBrushScale;
            CBUFFER_END

            float Posterize(float v, float steps)
            {
                return floor(v * steps) / max(1.0, steps - 1.0);
            }

            float TriplanarBrush(float3 worldPos, float3 worldNormal, float scale)
            {
                worldPos *= scale;

                float3 blend = abs(worldNormal);
                blend = pow(blend, 4.0);
                blend /= max(blend.x + blend.y + blend.z, 0.0001);

                float x = SAMPLE_TEXTURE2D(_BrushTex, sampler_BrushTex, worldPos.yz).r;
                float y = SAMPLE_TEXTURE2D(_BrushTex, sampler_BrushTex, worldPos.xz).r;
                float z = SAMPLE_TEXTURE2D(_BrushTex, sampler_BrushTex, worldPos.xy).r;

                return x * blend.x + y * blend.y + z * blend.z;
            }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                VertexPositionInputs pos = GetVertexPositionInputs(IN.positionOS.xyz);
                VertexNormalInputs nor = GetVertexNormalInputs(IN.normalOS);

                float3 tangentWS = normalize(TransformObjectToWorldDir(IN.tangentOS.xyz));
                float tangentSign = IN.tangentOS.w * GetOddNegativeScale();
                float3 bitangentWS = normalize(cross(nor.normalWS, tangentWS) * tangentSign);

                OUT.positionHCS = pos.positionCS;
                OUT.positionWS = pos.positionWS;
                OUT.normalWS = normalize(nor.normalWS);
                OUT.tangentWS = tangentWS;
                OUT.bitangentWS = bitangentWS;
                OUT.uv = TRANSFORM_TEX(IN.uv, _BaseMap);
                OUT.shadowCoord = GetShadowCoord(pos);

                return OUT;
            }

            float3 ApplyPaintedMainLight(float3 baseColor, float3 normalWS, Light lightData, float brush, float roughness, float metallic)
            {
                float ndotl = saturate(dot(normalWS, normalize(lightData.direction)));
                ndotl = saturate(ndotl + _LightWrap);

                float brushSigned = brush * 2.0 - 1.0;
                ndotl += brushSigned * _BrushStrength * 0.22;
                ndotl = saturate(ndotl);

                float band = Posterize(ndotl, _ShadowSteps);
                float lighting = lerp(ndotl, band, 0.55);

                float shadow = lerp(1.0, lightData.shadowAttenuation, _ShadowStrength);

                float3 shadowed = lerp(baseColor, baseColor * _ShadowColor.rgb, _ShadowStrength);
                float3 lit = lerp(baseColor * _HighlightColor.rgb * lightData.color, baseColor * lightData.color, saturate(metallic) * 0.35);

                float roughnessResponse = lerp(1.15, 0.65, saturate(roughness));
                float metallicResponse = lerp(1.0, 1.2, saturate(metallic));

                return lerp(shadowed, lit, lighting * shadow * roughnessResponse * metallicResponse);
            }

            float3 ApplyPaintedAdditionalLight(
                float3 currentColor,
                float3 baseColor,
                float3 normalWS,
                Light lightData,
                float brush,
                float roughness,
                float metallic
            )
            {
                float3 lightDir = normalize(lightData.direction);

                float rawNdotL = dot(normalWS, lightDir);
                float front = saturate(rawNdotL);
                float wrapped = saturate(rawNdotL * 0.5 + 0.5);

                float lighting = lerp(front, wrapped, _AdditionalLightWrap);
                lighting = max(lighting, 0.02);

                float band = Posterize(lighting, _ShadowSteps);
                lighting = lerp(lighting, band, _AdditionalLightSoftness);

                float atten = lightData.distanceAttenuation * lightData.shadowAttenuation;

                // Important:
                // attenuation controls the affected area.
                // brush only adds painterly texture, it does not erase the light.
                float brushDetail = lerp(0.85, 1.15, brush);
                lighting *= lerp(1.0, brushDetail, _AdditionalBrushInfluence);

                float influence = saturate(atten * _AdditionalLightStrength);
                influence *= lighting;

                float roughnessResponse = lerp(1.2, 0.6, saturate(roughness));
                influence *= roughnessResponse;
                influence *= lerp(1.0, 1.15, saturate(metallic));

                float center = pow(front, 2.0);
                float outer = saturate(wrapped * 0.7);

                float3 lightColor = lightData.color;

                float3 softTint = baseColor * lerp(float3(1,1,1), lightColor, _AdditionalLightTintStrength * 0.45);
                float3 midTint = baseColor * lerp(float3(1,1,1), lightColor, _AdditionalLightTintStrength * 0.85);
                float3 centerTint = baseColor * lerp(float3(1,1,1), lightColor * (1.0 + _AdditionalLightCenterBoost), _AdditionalLightTintStrength);

                float3 gradientTint = lerp(softTint, midTint, outer);
                gradientTint = lerp(gradientTint, centerTint, center);

                gradientTint *= lerp(0.92, 1.12, brush);

                return lerp(currentColor, gradientTint, influence);
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 normalWS = normalize(IN.normalWS);
                float3 tangentWS = normalize(IN.tangentWS);
                float3 bitangentWS = normalize(IN.bitangentWS);

                float3x3 tangentToWorld = float3x3(tangentWS, bitangentWS, normalWS);

                float3 viewDirWS = normalize(GetWorldSpaceViewDir(IN.positionWS));
                float3 viewDirTS = mul(transpose(tangentToWorld), viewDirWS);

                float heightSample = SAMPLE_TEXTURE2D(_HeightMap, sampler_HeightMap, IN.uv).r;
                float2 parallaxOffset = (viewDirTS.xy / max(viewDirTS.z, 0.25)) * ((heightSample - 0.5) * _HeightScale);

                float2 uv = IN.uv + parallaxOffset;

                half4 baseSample = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, uv) * _BaseColor;
                float3 baseColor = baseSample.rgb;

                float aoSample = SAMPLE_TEXTURE2D(_OcclusionMap, sampler_OcclusionMap, uv).r;
                float occlusion = lerp(1.0, aoSample, _OcclusionStrength);

                float metallicSample = SAMPLE_TEXTURE2D(_MetallicMap, sampler_MetallicMap, uv).r;
                float metallic = lerp(0.0, metallicSample, _MetallicStrength);

                float roughnessSample = SAMPLE_TEXTURE2D(_RoughnessMap, sampler_RoughnessMap, uv).r;
                float roughness = lerp(1.0, roughnessSample, _RoughnessStrength);

                float3 normalTS = UnpackNormalScale(SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, uv), _NormalScale);
                normalWS = normalize(mul(normalTS, tangentToWorld));

                float brush = TriplanarBrush(IN.positionWS, normalWS, _BrushScale);

                Light mainLight = GetMainLight(IN.shadowCoord);
                float3 color = ApplyPaintedMainLight(baseColor, normalWS, mainLight, brush, roughness, metallic);
                color *= occlusion;

                #ifdef _ADDITIONAL_LIGHTS
                    uint lightCount = GetAdditionalLightsCount();

                    for (uint i = 0u; i < lightCount; i++)
                    {
                        Light lightData = GetAdditionalLight(i, IN.positionWS);
                        color = ApplyPaintedAdditionalLight(color, baseColor, normalWS, lightData, brush, roughness, metallic);
                    }
                #endif

                return half4(color, baseSample.a);
            }

            ENDHLSL
        }

        Pass
        {
            Name "PaintedOutline"
            Tags { "LightMode"="SRPDefaultUnlit" }

            Cull Front
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS : TEXCOORD1;
            };

            TEXTURE2D(_BrushTex);
            SAMPLER(sampler_BrushTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _BaseColor;
                float4 _ShadowColor;
                float4 _HighlightColor;

                float _BrushScale;
                float _BrushStrength;
                float _ShadowStrength;
                float _ShadowSteps;
                float _LightWrap;

                float _AdditionalLightStrength;
                float _AdditionalLightWrap;
                float _AdditionalLightSoftness;
                float _AdditionalLightTintStrength;
                float _AdditionalBrushInfluence;
                float _AdditionalLightCenterBoost;

                float _NormalScale;
                float _OcclusionStrength;
                float _MetallicStrength;
                float _RoughnessStrength;
                float _HeightScale;

                float4 _OutlineColor;
                float _OutlineWidth;
                float _OutlineErosion;
                float _OutlineBrushScale;
            CBUFFER_END

            float OutlineBrush(float3 worldPos, float3 worldNormal)
            {
                worldPos *= _OutlineBrushScale;

                float3 blend = abs(worldNormal);
                blend = pow(blend, 4.0);
                blend /= max(blend.x + blend.y + blend.z, 0.0001);

                float x = SAMPLE_TEXTURE2D_LOD(_BrushTex, sampler_BrushTex, worldPos.yz, 0).r;
                float y = SAMPLE_TEXTURE2D_LOD(_BrushTex, sampler_BrushTex, worldPos.xz, 0).r;
                float z = SAMPLE_TEXTURE2D_LOD(_BrushTex, sampler_BrushTex, worldPos.xy, 0).r;

                return x * blend.x + y * blend.y + z * blend.z;
            }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 normalWS = normalize(TransformObjectToWorldNormal(IN.normalOS));
                float3 positionWS = TransformObjectToWorld(IN.positionOS.xyz);

                float brush = OutlineBrush(positionWS, normalWS);
                float width = _OutlineWidth * lerp(0.35, 1.25, brush);

                positionWS += normalWS * width;

                OUT.positionWS = positionWS;
                OUT.normalWS = normalWS;
                OUT.positionHCS = TransformWorldToHClip(positionWS);

                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float brush = OutlineBrush(IN.positionWS, IN.normalWS);
                clip(brush - _OutlineErosion);

                return _OutlineColor;
            }

            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }

            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Back

            HLSLPROGRAM

            #pragma vertex ShadowPassVertex
            #pragma fragment ShadowPassFragment
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
            };

            Varyings ShadowPassVertex(Attributes IN)
            {
                Varyings OUT;

                float3 positionWS = TransformObjectToWorld(IN.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(IN.normalOS);

                #if _CASTING_PUNCTUAL_LIGHT_SHADOW
                    float3 lightDirectionWS = normalize(_LightPosition - positionWS);
                #else
                    float3 lightDirectionWS = _LightDirection;
                #endif

                OUT.positionCS = TransformWorldToHClip(
                    ApplyShadowBias(positionWS, normalWS, lightDirectionWS)
                );

                #if UNITY_REVERSED_Z
                    OUT.positionCS.z = min(OUT.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #else
                    OUT.positionCS.z = max(OUT.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #endif

                return OUT;
            }

            half4 ShadowPassFragment(Varyings IN) : SV_Target
            {
                return 0;
            }

            ENDHLSL
        }
    }
}
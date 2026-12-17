Shader "Nitro/Surface"
{
    Properties
    {
        _MainTex ("Tex", 2D) = "white" {}
        _Tint ("Tint", Color) = (1,1,1,1)
        _Tiling ("Tiling", Float) = 1
        _Emis ("Emissive", Float) = 0
        _Rim ("Rim", Float) = 0.2
        _Gloss ("Gloss", Float) = 1
        _Accent ("Accent", Color) = (1,1,1,1)
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        Cull Off
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "UnityCG.cginc"
            sampler2D _MainTex; fixed4 _Tint, _Accent;
            half _Tiling, _Emis, _Rim, _Gloss;
            fixed4 _NFogCol; half _NFogDens;
            struct appdata { float4 vertex : POSITION; float3 normal : NORMAL; float2 uv : TEXCOORD0; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; half3 n : TEXCOORD1; half3 v : TEXCOORD2; half fog : TEXCOORD3; };
            v2f vert(appdata i)
            {
                v2f o; o.pos = UnityObjectToClipPos(i.vertex);
                o.uv = i.uv * _Tiling;
                o.n = UnityObjectToWorldNormal(i.normal);
                float3 wp = mul(unity_ObjectToWorld, i.vertex).xyz;
                o.v = normalize(_WorldSpaceCameraPos - wp);
                half d = distance(_WorldSpaceCameraPos, wp);
                o.fog = saturate(exp2(-(_NFogDens * d) * (_NFogDens * d) * 1.4427));
                return o;
            }
            fixed4 frag(v2f i) : SV_Target
            {
                fixed3 tex = tex2D(_MainTex, i.uv).rgb * _Tint.rgb;
                half3 n = normalize(i.n);
                half3 L = normalize(half3(0.35, 0.85, 0.4));
                half ndl = abs(dot(n, L));
                // cel shading 3 tingkat (halus di antara band)
                half band = ndl < 0.30 ? 0.55 : (ndl < 0.65 ? 0.80 : 1.05);
                half3 col = tex * band;
                // rim light
                half rim = pow(1.0 - saturate(abs(dot(n, i.v))), 3.0) * _Rim;
                col += rim * _NFogCol.rgb * 1.2;
                // pantulan langit palsu (gloss)
                half3 r = reflect(-i.v, n);
                half sky = saturate(r.y * 0.5 + 0.5);
                col += _Gloss * 0.08 * sky * sky * _NFogCol.rgb * ndl;
                // emisi neon
                col += _Emis * tex * 1.5;
                col = lerp(_NFogCol.rgb, col, i.fog);
                return fixed4(col, 1);
            }
            ENDCG
        }
    }
    Fallback "Unlit/Texture"
}

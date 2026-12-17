Shader "Nitro/Sky"
{
    Properties { _Top ("Top", Color) = (0.2,0.45,0.9,1) _Horizon ("Horizon", Color) = (0.7,0.85,1,1) _Bottom ("Bottom", Color) = (0.3,0.35,0.4,1) }
    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" }
        Cull Off ZWrite Off
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            fixed4 _Top, _Horizon, _Bottom;
            struct v2f { float4 pos : SV_POSITION; float3 dir : TEXCOORD0; };
            v2f vert(float4 v : POSITION) { v2f o; o.pos = UnityObjectToClipPos(v); o.dir = v.xyz; return o; }
            fixed4 frag(v2f i) : SV_Target
            {
                float h = normalize(i.dir).y;
                fixed3 c = h > 0 ? lerp(_Horizon.rgb, _Top.rgb, pow(saturate(h), 0.55)) : lerp(_Horizon.rgb, _Bottom.rgb, saturate(-h * 3.0));
                return fixed4(c, 1);
            }
            ENDCG
        }
    }
}

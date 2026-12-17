using System.Collections.Generic;
using UnityEngine;

namespace NitroRush
{
    /// Lintasan prosedural. Satuan: meter. Port dari generator yang sudah divalidasi 300/300 (Tools/preview).
    public class Track : MonoBehaviour
    {
        public const float Skirt = 22f;
        public LevelSpec Spec; public bool Closed, Enclosed;
        public Vector2[] P; public float[] Z; public Vector3[] Pos, Tan, Right;
        public int N; public float Sp, Total, Half, Limit, MinR, WallH = 7f, StartS;
        public Vector2 BoundsMin, BoundsMax;

        static float PolyLen(List<Vector2> p, bool closed)
        { float l = 0; for (int i = 0; i + 1 < p.Count; i++) l += Vector2.Distance(p[i], p[i + 1]); if (closed) l += Vector2.Distance(p[p.Count - 1], p[0]); return l; }

        static float MinRadius(List<Vector2> P, bool closed, int stride)
        {
            int n = P.Count; float mn = 1e9f; int cnt = closed ? n : n - 2 * stride;
            for (int i = 0; i < cnt; i++)
            {
                int a = closed ? (i - stride + n) % n : i, b = closed ? i : i + stride, c = closed ? (i + stride) % n : i + 2 * stride;
                Vector2 A = P[a], B = P[b], C = P[c];
                float area = 0.5f * Mathf.Abs((B.x - A.x) * (C.y - A.y) - (B.y - A.y) * (C.x - A.x)); if (area < 0.0001f) continue;
                float R = Vector2.Distance(A, B) * Vector2.Distance(B, C) * Vector2.Distance(C, A) / (4f * area); if (R < mn) mn = R;
            }
            return mn;
        }

        static List<Vector2> Resample(List<Vector2> In, bool closed, float tgt, out float sp)
        {
            int M = In.Count; var cum = new float[M]; for (int i = 1; i < M; i++) cum[i] = cum[i - 1] + Vector2.Distance(In[i], In[i - 1]);
            float total = cum[M - 1]; if (closed) total += Vector2.Distance(In[M - 1], In[0]);
            int N = Mathf.Max(8, Mathf.RoundToInt(total / tgt)); sp = total / N; int cnt = closed ? N : N + 1;
            var o = new List<Vector2>(cnt); int seg = 0;
            for (int i = 0; i < cnt; i++)
            {
                float s = Mathf.Min(i * sp, total - 0.001f);
                while (seg + 1 < M && cum[seg + 1] <= s) seg++;
                int nx = (seg + 1) % M; float s0 = cum[seg], s1 = seg + 1 < M ? cum[seg + 1] : total;
                float t = (s1 - s0) > 1e-4f ? (s - s0) / (s1 - s0) : 0f;
                o.Add(Vector2.Lerp(In[seg], In[nx], t));
            }
            return o;
        }

        public void Generate(LevelSpec spec)
        {
            Spec = spec; Closed = spec.Mode != RaceMode.Sprint; Enclosed = Catalog.Areas[spec.Area].Enclosed;
            var R = new Catalog.Rng(spec.Seed);
            Half = spec.Width * 0.5f; Limit = Half + (Enclosed ? 1.2f : Skirt);
            float halfExt = Limit + (Enclosed ? 0f : Skirt); MinR = halfExt * 1.2f; float target = spec.LengthM;
            var raw = new List<Vector2>(); float scale = 1f;
            if (Closed)
            {
                var A = new float[8]; var Ph = new float[8];
                for (int k = 2; k <= 7; k++) { A[k] = R.R(0.5f, 1f) * spec.Curv * 0.55f / Mathf.Pow(k, 1.1f); Ph[k] = R.F() * 6.2831853f; }
                float asp = R.R(0.6f, 1f);
                for (int at = 0; at < 14; at++)
                {
                    raw.Clear(); int M = 720;
                    for (int i = 0; i < M; i++)
                    {
                        float th = 6.2831853f * i / M; float r = 1f;
                        for (int k = 2; k <= 7; k++) r += scale * A[k] * Mathf.Sin(k * th + Ph[k]);
                        raw.Add(new Vector2(Mathf.Cos(th) * r, Mathf.Sin(th) * r * asp));
                    }
                    float f = target / PolyLen(raw, true); for (int i = 0; i < raw.Count; i++) raw[i] *= f;
                    if (MinRadius(raw, true, 6) >= MinR) break;
                    scale *= 0.82f; asp = Mathf.Lerp(asp, 1f, 0.25f);
                }
            }
            else
            {
                float Ds = 2.5f; int M = Mathf.Max(16, Mathf.RoundToInt(target / Ds));
                var A = new float[4]; var Ph = new float[4]; var Lam = new float[4]; float sum = 0;
                for (int k = 1; k <= 3; k++) { A[k] = R.R(0.4f, 1f) * spec.Curv / k; Ph[k] = R.F() * 6.2831853f; Lam[k] = target / (k * R.R(0.7f, 1.3f)); sum += A[k]; }
                if (sum > 1.25f) for (int k = 1; k <= 3; k++) A[k] *= 1.25f / sum;
                for (int at = 0; at < 10; at++)
                {
                    raw.Clear(); Vector2 p = Vector2.zero;
                    for (int i = 0; i <= M; i++)
                    {
                        float s = i * Ds; float h = 0;
                        for (int k = 1; k <= 3; k++) h += scale * A[k] * Mathf.Sin(6.2831853f * s / Lam[k] + Ph[k]);
                        raw.Add(p); p += new Vector2(Mathf.Cos(h), Mathf.Sin(h)) * Ds;
                    }
                    if (MinRadius(raw, false, 5) >= MinR) break;
                    scale *= 0.82f;
                }
            }
            var pts = Resample(raw, Closed, 5f, out Sp); N = pts.Count; P = pts.ToArray();
            Total = Closed ? N * Sp : (N - 1) * Sp;
            var R2 = new Catalog.Rng(spec.Seed ^ 0x5bd1e995);
            float amp = Mathf.Min(25f, spec.Hill * 0.009f * Total), p1 = R2.F() * 6.283f, p2 = R2.F() * 6.283f, p3 = R2.F() * 6.283f;
            Z = new float[N]; float zmin = 1e9f;
            for (int i = 0; i < N; i++)
            {
                float u = 6.2831853f * (i * Sp) / Total;
                Z[i] = amp * (Mathf.Sin(u + p1) + 0.45f * Mathf.Sin(2 * u + p2) + 0.2f * Mathf.Sin(3 * u + p3)) * 0.55f;
                if (Z[i] < zmin) zmin = Z[i];
            }
            if (!Closed) { Z[0] = Mathf.Lerp(Z[0], 0f, 1f); }
            Pos = new Vector3[N]; Tan = new Vector3[N]; Right = new Vector3[N];
            BoundsMin = new Vector2(1e9f, 1e9f); BoundsMax = new Vector2(-1e9f, -1e9f);
            for (int i = 0; i < N; i++)
            {
                Pos[i] = new Vector3(P[i].x, Z[i], P[i].y);
                int a = Closed ? (i - 1 + N) % N : Mathf.Max(0, i - 1), b = Closed ? (i + 1) % N : Mathf.Min(N - 1, i + 1);
                Vector2 t = (P[b] - P[a]).normalized; Tan[i] = new Vector3(t.x, 0, t.y); Right[i] = new Vector3(t.y, 0, -t.x);
                BoundsMin = Vector2.Min(BoundsMin, P[i]); BoundsMax = Vector2.Max(BoundsMax, P[i]);
            }
            StartS = Closed ? 0f : 45f;
        }

        // ---------- Query / sample
        public int Wrap(int i) { return Closed ? ((i % N) + N) % N : Mathf.Clamp(i, 0, N - 1); }
        public float WrapS(float s) { return Closed ? ((s % Total) + Total) % Total : Mathf.Clamp(s, 0f, Total); }

        public void SampleAt(float s, out Vector3 pos, out Vector3 tan, out Vector3 right)
        {
            s = WrapS(s); float f = s / Sp; int i = Mathf.FloorToInt(f); float t = f - i;
            int a = Wrap(i), b = Wrap(i + 1);
            pos = Vector3.Lerp(Pos[a], Pos[b], t); tan = Vector3.Slerp(Tan[a], Tan[b], t).normalized; right = new Vector3(tan.z, 0, -tan.x);
        }

        /// Cari segmen terdekat (pencarian lokal dari hint). Hasil: s (jarak sepanjang lintasan), lateral (+kanan), tinggi jalan.
        public void Query(Vector3 p, ref int hint, out float s, out float lateral, out float h, out Vector3 tan)
        {
            int best = hint; float bd = 1e18f; int range = 14;
            for (int pass = 0; pass < 2; pass++)
            {
                int lo = pass == 0 ? -range : 0, hi = pass == 0 ? range : N - 1;
                for (int k = lo; k <= hi; k++)
                {
                    int i = pass == 0 ? Wrap(hint + k) : k;
                    float dx = Pos[i].x - p.x, dz = Pos[i].z - p.z; float d = dx * dx + dz * dz;
                    if (d < bd) { bd = d; best = i; }
                }
                if (bd < (Half + 12f) * (Half + 12f)) break;
            }
            hint = best;
            int a = best, c0 = Wrap(best - 1), c1 = Wrap(best + 1);
            // pilih segmen (best, best+1) atau (best-1, best) yang proyeksinya valid
            float ts; int sa;
            Vector3 d1 = Pos[c1] - Pos[a]; d1.y = 0; Vector3 w = p - Pos[a]; w.y = 0;
            float proj1 = Vector3.Dot(w, d1) / Mathf.Max(0.0001f, d1.sqrMagnitude);
            if (proj1 >= 0f && (Closed || best < N - 1)) { sa = a; ts = Mathf.Clamp01(proj1); }
            else
            {
                Vector3 d0 = Pos[a] - Pos[c0]; d0.y = 0; Vector3 w0 = p - Pos[c0]; w0.y = 0;
                float proj0 = Vector3.Dot(w0, d0) / Mathf.Max(0.0001f, d0.sqrMagnitude);
                sa = c0; ts = Mathf.Clamp01(proj0);
                if (!Closed && best == 0) { sa = 0; ts = Mathf.Clamp01(proj1); }
            }
            int sb = Wrap(sa + 1);
            Vector3 cp = Vector3.Lerp(Pos[sa], Pos[sb], ts); tan = Vector3.Slerp(Tan[sa], Tan[sb], ts).normalized;
            Vector3 rt = new Vector3(tan.z, 0, -tan.x);
            lateral = Vector3.Dot(new Vector3(p.x - cp.x, 0, p.z - cp.z), rt);
            h = cp.y; s = (sa + ts) * Sp; if (Closed && sa == N - 1) s = (N - 1 + ts) * Sp;
        }

        public float SurfaceDrop(float absLat)
        {
            if (Enclosed) return 0f; float d = Mathf.Clamp01((absLat - (Half + 8f)) / 14f); return d * 6f;
        }

        /// Kecepatan aman (m/s) dari kelengkungan, dengan propagasi pengereman mundur.
        public float[] SafeSpeed;
        public void BuildSafeSpeed(float maxMs, float lat)
        {
            SafeSpeed = new float[N];
            for (int i = 0; i < N; i++)
            {
                int a = Wrap(i - 2), b = Wrap(i + 2); Vector3 A = Pos[a], B = Pos[i], C = Pos[b];
                float area = 0.5f * Mathf.Abs((B.x - A.x) * (C.z - A.z) - (B.z - A.z) * (C.x - A.x));
                float R = 9999f; if (area > 0.001f) R = Vector2.Distance(new Vector2(A.x, A.z), new Vector2(B.x, B.z)) * Vector2.Distance(new Vector2(B.x, B.z), new Vector2(C.x, C.z)) * Vector2.Distance(new Vector2(C.x, C.z), new Vector2(A.x, A.z)) / (4f * area);
                SafeSpeed[i] = Mathf.Min(maxMs, Mathf.Sqrt(lat * 9.8f * Mathf.Max(8f, R)));
            }
            for (int it = 0; it < (Closed ? 2 : 1); it++)
                for (int i = N - 1; i >= 0; i--)
                { int nx = Wrap(i + 1); if (!Closed && i == N - 1) continue; float lim = Mathf.Sqrt(SafeSpeed[nx] * SafeSpeed[nx] + 2f * 14f * Sp); if (SafeSpeed[i] > lim) SafeSpeed[i] = lim; }
        }
        public float SafeAt(float s) { return SafeSpeed[Wrap(Mathf.FloorToInt(WrapS(s) / Sp))]; }

        // ---------- Mesh
        class MB
        {
            public List<Vector3> V = new List<Vector3>(); public List<Vector2> U = new List<Vector2>(); public List<int> T = new List<int>();
            public int Add(Vector3 v, Vector2 u) { V.Add(v); U.Add(u); return V.Count - 1; }
            public void Quad(int a, int b, int c, int d) { T.Add(a); T.Add(b); T.Add(c); T.Add(a); T.Add(c); T.Add(d); }
            public Mesh Build(string n) { var m = new Mesh { name = n }; m.indexFormat = V.Count > 65000 ? UnityEngine.Rendering.IndexFormat.UInt32 : UnityEngine.Rendering.IndexFormat.UInt16; m.SetVertices(V); m.SetUVs(0, U); m.SetTriangles(T, 0); m.RecalculateNormals(); m.RecalculateBounds(); return m; }
        }

        GameObject Part(string name, Mesh m, Material mat) { var g = new GameObject(name); g.transform.SetParent(transform, false); g.AddComponent<MeshFilter>().sharedMesh = m; var r = g.AddComponent<MeshRenderer>(); r.sharedMaterial = mat; r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off; r.receiveShadows = false; return g; }

        public void BuildVisual(int sceneryDensity)
        {
            var A = Catalog.Areas[Spec.Area]; Color accent = A.Accent;
            var road = new MB(); var curb = new MB(); var side = new MB(); var wall = new MB(); var ceil = new MB(); var glow = new MB(); var start = new MB();
            int cnt = Closed ? N + 1 : N; float zmin = 1e9f; foreach (float z in Z) if (z < zmin) zmin = z;
            float uSc = 1f / 6f;
            for (int k = 0; k < cnt; k++)
            {
                int i = Closed ? k % N : k; float v = k * Sp * uSc; Vector3 c = Pos[i], r = Right[i];
                bool first = k == 0;
                int r0 = road.Add(c - r * Half, new Vector2(0, v)), r1 = road.Add(c + r * Half, new Vector2(1, v));
                // curb (garis merah-putih)
                float cw = 0.7f; float cv = k * Sp * 0.5f;
                int c0 = curb.Add(c - r * Half + Vector3.up * 0.02f, new Vector2(0, cv)), c1 = curb.Add(c - r * (Half + cw) + Vector3.up * 0.02f, new Vector2(1, cv));
                int c2 = curb.Add(c + r * Half + Vector3.up * 0.02f, new Vector2(0, cv)), c3 = curb.Add(c + r * (Half + cw) + Vector3.up * 0.02f, new Vector2(1, cv));
                if (!first) { int n = road.V.Count; road.Quad(n - 4, n - 2, n - 1, n - 3); int m2 = curb.V.Count; curb.Quad(m2 - 8, m2 - 4, m2 - 3, m2 - 7); curb.Quad(m2 - 6, m2 - 2, m2 - 1, m2 - 5); }
                if (Enclosed)
                {
                    float lim = Limit;
                    int w0 = wall.Add(c - r * lim, new Vector2(0, v * 2)), w1 = wall.Add(c - r * lim + Vector3.up * WallH, new Vector2(1, v * 2));
                    int w2 = wall.Add(c + r * lim, new Vector2(0, v * 2)), w3 = wall.Add(c + r * lim + Vector3.up * WallH, new Vector2(1, v * 2));
                    int s0 = side.Add(c - r * (Half + cw), new Vector2(0, v)), s1 = side.Add(c - r * lim, new Vector2(1, v));
                    int s2 = side.Add(c + r * (Half + cw), new Vector2(0, v)), s3 = side.Add(c + r * lim, new Vector2(1, v));
                    int e0 = ceil.Add(c - r * lim + Vector3.up * WallH, new Vector2(0, v)), e1 = ceil.Add(c + r * lim + Vector3.up * WallH, new Vector2(1, v));
                    // strip cahaya neon di dinding & plafon
                    float gy = 2.4f; float gw = 0.25f;
                    int g0 = glow.Add(c - r * (lim - 0.02f) + Vector3.up * gy, new Vector2(0, v * 4)), g1 = glow.Add(c - r * (lim - 0.02f) + Vector3.up * (gy + gw), new Vector2(1, v * 4));
                    int g2 = glow.Add(c + r * (lim - 0.02f) + Vector3.up * gy, new Vector2(0, v * 4)), g3 = glow.Add(c + r * (lim - 0.02f) + Vector3.up * (gy + gw), new Vector2(1, v * 4));
                    int g4 = glow.Add(c - r * 0.6f + Vector3.up * (WallH - 0.03f), new Vector2(0, v * 4)), g5 = glow.Add(c + r * 0.6f + Vector3.up * (WallH - 0.03f), new Vector2(1, v * 4));
                    if (!first)
                    {
                        int n = wall.V.Count; wall.Quad(n - 8, n - 4, n - 3, n - 7); wall.Quad(n - 6, n - 2, n - 1, n - 5);
                        int m3 = side.V.Count; side.Quad(m3 - 8, m3 - 4, m3 - 3, m3 - 7); side.Quad(m3 - 6, m3 - 2, m3 - 1, m3 - 5);
                        int m4 = ceil.V.Count; ceil.Quad(m4 - 4, m4 - 2, m4 - 1, m4 - 3);
                        int m5 = glow.V.Count; glow.Quad(m5 - 12, m5 - 6, m5 - 5, m5 - 11); glow.Quad(m5 - 10, m5 - 4, m5 - 3, m5 - 9); glow.Quad(m5 - 8, m5 - 2, m5 - 1, m5 - 7);
                    }
                }
                else
                {
                    float near = Half + cw, mid = Half + 8f, far = Half + 8f + 14f;
                    int s0 = side.Add(c - r * near, new Vector2(0, v * 2)), s1 = side.Add(c - r * mid, new Vector2(1, v * 2)), s2 = side.Add(c - r * far + Vector3.down * 6f, new Vector2(2, v * 2));
                    int s3 = side.Add(c + r * near, new Vector2(0, v * 2)), s4 = side.Add(c + r * mid, new Vector2(1, v * 2)), s5 = side.Add(c + r * far + Vector3.down * 6f, new Vector2(2, v * 2));
                    if (!first)
                    {
                        int n = side.V.Count; side.Quad(n - 12, n - 6, n - 5, n - 11); side.Quad(n - 11, n - 5, n - 4, n - 10);
                        side.Quad(n - 9, n - 3, n - 2, n - 8); side.Quad(n - 8, n - 2, n - 1, n - 7);
                    }
                }
            }
            // garis start/finish
            { Vector3 sp, st, sr; SampleAt(StartS, out sp, out st, out sr); int a = start.Add(sp - sr * Half + Vector3.up * 0.04f, new Vector2(0, 0)); int b = start.Add(sp + sr * Half + Vector3.up * 0.04f, new Vector2(12, 0));
              int c2 = start.Add(sp + sr * Half + st * 2.4f + Vector3.up * 0.04f, new Vector2(12, 1)); int d = start.Add(sp - sr * Half + st * 2.4f + Vector3.up * 0.04f, new Vector2(0, 1)); start.Quad(a, d, c2, b); }

            var mRoad = Surf("T_Road", Color.white, 0.8f, 0f, 0.15f, 1f); var mCurb = Surf("T_Curb", Color.white, 0.5f, 0f, 0.1f, 1f);
            Material mSide, mWall, mCeil, mGlow, mGround;
            if (Enclosed)
            {
                mSide = Surf("T_Asphalt", new Color(.6f, .6f, .65f), 1f, 0f, 0.05f, 1f);
                mWall = Surf("T_Concrete", Color.Lerp(Color.white, A.Accent, 0.12f), 1f, 0f, 0.2f, 1f);
                mCeil = Surf("T_Metal", new Color(.5f, .5f, .55f), 1f, 0f, 0.1f, 1f);
                mGlow = Surf("T_LightStrip", A.Accent, 1f, 1.6f, 0f, 1f);
            }
            else { mSide = Surf("T_Sand", Color.white, 0.6f, 0f, 0.05f, 1f); mWall = mCeil = mGlow = null; }
            Part("Road", road.Build("road"), mRoad); Part("Curb", curb.Build("curb"), mCurb); Part("Side", side.Build("side"), mSide);
            Part("Start", start.Build("start"), Surf("T_Checker", Color.white, 1f, 0f, 0.1f, 1f));
            if (Enclosed) { Part("Wall", wall.Build("wall"), mWall); Part("Ceil", ceil.Build("ceil"), mCeil); Part("Glow", glow.Build("glow"), mGlow); }
            else
            {
                // tanah luas (hijau) di bawah semuanya
                var gm = new MB(); float g0 = zmin - 6.2f; Vector2 cmin = BoundsMin - Vector2.one * 400f, cmax = BoundsMax + Vector2.one * 400f; float uvs = 1f / 12f;
                int q0 = gm.Add(new Vector3(cmin.x, g0, cmin.y), new Vector2(cmin.x * uvs, cmin.y * uvs)), q1 = gm.Add(new Vector3(cmax.x, g0, cmin.y), new Vector2(cmax.x * uvs, cmin.y * uvs));
                int q2 = gm.Add(new Vector3(cmax.x, g0, cmax.y), new Vector2(cmax.x * uvs, cmax.y * uvs)), q3 = gm.Add(new Vector3(cmin.x, g0, cmax.y), new Vector2(cmin.x * uvs, cmax.y * uvs));
                gm.Quad(q0, q3, q2, q1); mGround = Surf("T_Grass", Color.white, 1f, 0f, 0.05f, 1f); Part("Ground", gm.Build("ground"), mGround);
                BuildScenery(sceneryDensity, zmin);
            }
        }

        static Shader surfShader;
        public static Shader SurfShader() { if (surfShader == null) surfShader = Resources.Load<Shader>("Shaders/NitroSurface"); if (surfShader == null) surfShader = Shader.Find("Nitro/Surface"); if (surfShader == null) surfShader = Shader.Find("Unlit/Texture"); return surfShader; }
        public static Material Surf(string tex, Color tint, float tiling, float emis, float rim, float gloss)
        {
            var m = new Material(SurfShader()); var t = Resources.Load<Texture2D>("Textures/" + tex);
            if (t != null) m.SetTexture("_MainTex", t); m.SetColor("_Tint", tint); m.SetFloat("_Tiling", tiling); m.SetFloat("_Emis", emis); m.SetFloat("_Rim", rim); m.SetFloat("_Gloss", gloss);
            return m;
        }

        void BuildScenery(int density, float zmin)
        {
            if (density <= 0) return;
            var trunk = new List<CombineInstance>(); var leaf = new List<CombineInstance>();
            var cyl = GetPrim(PrimitiveType.Cylinder); var cone = GetPrim(PrimitiveType.Sphere);
            var R = new Catalog.Rng(Spec.Seed + 99); int count = Mathf.Clamp(density, 0, 200);
            for (int i = 0; i < count; i++)
            {
                int idx = Mathf.FloorToInt(R.F() * (N - 1)); float side = R.F() < 0.5f ? -1f : 1f; float off = Half + R.R(10f, 60f);
                Vector3 p = Pos[idx] + Right[idx] * side * off; float drop = SurfaceDrop(off);
                // hindari pohon di atas jalur lintasan lain
                bool bad = false; for (int j = 0; j < N; j += 3) { float dx = Pos[j].x - p.x, dz = Pos[j].z - p.z; if (dx * dx + dz * dz < (Half + 5f) * (Half + 5f)) { bad = true; break; } }
                if (bad) continue;
                float y = Pos[idx].y - Mathf.Max(drop, 0f); float h = R.R(3f, 7f);
                var tm = Matrix4x4.TRS(new Vector3(p.x, y + h * 0.4f, p.z), Quaternion.identity, new Vector3(0.6f, h * 0.4f, 0.6f)); trunk.Add(new CombineInstance { mesh = cyl, transform = tm });
                var lm = Matrix4x4.TRS(new Vector3(p.x, y + h * 0.9f, p.z), Quaternion.identity, new Vector3(h * 0.7f, h * 0.7f, h * 0.7f)); leaf.Add(new CombineInstance { mesh = cone, transform = lm });
            }
            if (trunk.Count == 0) return;
            var mt = new Mesh(); mt.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32; mt.CombineMeshes(trunk.ToArray(), true, true);
            var ml = new Mesh(); ml.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32; ml.CombineMeshes(leaf.ToArray(), true, true);
            Part("Trunks", mt, Surf("T_Concrete", new Color(.45f, .3f, .18f), 1f, 0f, 0.1f, 1f)); Part("Leaves", ml, Surf("T_Grass", new Color(.35f, .75f, .3f), 2f, 0f, 0.25f, 1f));
        }
        static Mesh primCube, primCyl, primSph;
        public static Mesh GetPrim(PrimitiveType t)
        {
            ref Mesh slot = ref primCube; if (t == PrimitiveType.Cylinder) slot = ref primCyl; else if (t == PrimitiveType.Sphere) slot = ref primSph;
            if (slot == null) { var g = GameObject.CreatePrimitive(t); slot = g.GetComponent<MeshFilter>().sharedMesh; Object.Destroy(g); }
            return slot;
        }
    }
}

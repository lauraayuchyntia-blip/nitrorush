using System.Collections.Generic;
using UnityEngine;

namespace NitroRush
{
    public static class Mats
    {
        static readonly Dictionary<string, Material> cache = new Dictionary<string, Material>();
        public static Material Get(string tex, Color tint, float tiling = 1f, float emis = 0f, float rim = 0.25f, float gloss = 1f)
        {
            string k = tex + tint.ToString() + tiling + emis + rim + gloss; Material m;
            if (!cache.TryGetValue(k, out m)) { m = Track.Surf(tex, tint, tiling, emis, rim, gloss); cache[k] = m; }
            return m;
        }
        public static void Clear() { cache.Clear(); }
    }

    public class Vehicle : MonoBehaviour
    {
        // ---- kontrol
        public float Steer, Throttle, Brake; public bool Handbrake, NitroOn;
        // ---- data
        public CarSetup Setup; public CarStats St; public bool IsAI, IsPlayer; public string Label = "";
        public Color BodyColor;
        public float Speed;            // m/s sepanjang arah hadap
        public Vector2 Vel;            // kecepatan dunia xz
        public float Yaw;              // derajat
        public float Rpm, NitroLeft; public int Gear = 1;
        public bool Drifting, Nitroing, HitWall; public float WallHitTimer;
        // ---- balapan
        public int Hint; public float S, Lat, Progress, PrevS; public bool Finished; public float FinishTime; public int Place; public int CheckpointsHit;
        public Track Trk; public float AiMul = 1f; public float AiLane; public float AiTopMs;

        Transform wheelFL, wheelFR, wheelRL, wheelRR; float wheelSpin; Transform flame; Transform root; Renderer[] tail;
        AudioSource eng; GameObject underglow; public bool Muted;
        float curY; float pitch, roll; float len = 4.3f, wid = 1.8f;

        // ---------------------------------------------------------------- visual
        struct BodyStyle { public float L, W, H, CL, CH, CZ; public BodyStyle(float l, float w, float h, float cl, float ch, float cz) { L = l; W = w; H = h; CL = cl; CH = ch; CZ = cz; } }
        static BodyStyle StyleOf(Body b)
        {
            switch (b)
            {
                case Body.Hatch: return new BodyStyle(3.7f, 1.72f, .55f, 1.8f, .5f, -.2f);
                case Body.Sedan: return new BodyStyle(4.5f, 1.78f, .55f, 2.0f, .5f, -.1f);
                case Body.Coupe: return new BodyStyle(4.3f, 1.82f, .5f, 1.6f, .42f, -.25f);
                case Body.Muscle: return new BodyStyle(4.7f, 1.9f, .6f, 1.7f, .45f, -.3f);
                case Body.Super: return new BodyStyle(4.4f, 1.95f, .42f, 1.4f, .36f, -.1f);
                default: return new BodyStyle(4.5f, 1.9f, .75f, 2.2f, .6f, -.2f);
            }
        }

        GameObject Cube(Transform p, string n, Vector3 pos, Vector3 scale, Material m, Vector3? euler = null)
        {
            var g = new GameObject(n); g.transform.SetParent(p, false); g.transform.localPosition = pos; g.transform.localScale = scale;
            if (euler.HasValue) g.transform.localEulerAngles = euler.Value;
            g.AddComponent<MeshFilter>().sharedMesh = Track.GetPrim(PrimitiveType.Cube); var r = g.AddComponent<MeshRenderer>(); r.sharedMaterial = m; r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off; r.receiveShadows = false; return g;
        }
        GameObject Cyl(Transform p, string n, Vector3 pos, Vector3 scale, Material m, Vector3 euler)
        {
            var g = Cube(p, n, pos, scale, m, euler); g.GetComponent<MeshFilter>().sharedMesh = Track.GetPrim(PrimitiveType.Cylinder); return g;
        }
        GameObject Sph(Transform p, string n, Vector3 pos, Vector3 scale, Material m)
        {
            var g = Cube(p, n, pos, scale, m); g.GetComponent<MeshFilter>().sharedMesh = Track.GetPrim(PrimitiveType.Sphere); return g;
        }

        public void Build(CarSetup setup, bool ai, int aiColorSeed = 0)
        {
            Setup = setup; IsAI = ai; St = Catalog.Compute(setup);
            var car = Catalog.FindCar(setup.CarId);
            BodyColor = car.Col; if (setup.Paint > 0) BodyColor = Catalog.Paints[setup.Paint];
            if (ai) { var rr = new Catalog.Rng(aiColorSeed * 131 + 7); BodyColor = Color.HSVToRGB(rr.F(), 0.75f, 0.95f); }
            RefreshVisual();
        }

        public void RefreshVisual()
        {
            if (root != null) Destroy(root.gameObject);
            St = Catalog.Compute(Setup);
            var car = Catalog.FindCar(Setup.CarId); var bs = StyleOf(car.Body); len = bs.L; wid = bs.W;
            root = new GameObject("Visual").transform; root.SetParent(transform, false);
            int T(Slot s) { return Setup.Tier((int)s); }
            var mBody = Mats.Get("T_Noise", BodyColor, 3f, 0f, 0.35f, 1.5f);
            var mDark = Mats.Get("T_Carbon", new Color(.12f, .12f, .14f), 4f, 0f, 0.1f, 0.5f);
            var mGlass = Mats.Get("T_Noise", new Color(.08f, .12f, .18f), 1f, 0f, 0.7f, 2.5f);
            var mCarbon = Mats.Get("T_Carbon", Color.white, 6f, 0f, 0.3f, 1.2f);
            var mMetal = Mats.Get("T_Metal", new Color(.85f, .87f, .92f), 1f, 0f, 0.3f, 1.5f);
            var mTire = Mats.Get("T_Carbon", new Color(.08f, .08f, .09f), 3f, 0f, 0.05f, 0f);
            float baseY = 0.30f + St.Height; float hw = wid * 0.5f;
            // badan bawah + kabin
            Cube(root, "Body", new Vector3(0, baseY + bs.H * 0.5f, 0), new Vector3(wid, bs.H, len), mBody);
            Cube(root, "Cabin", new Vector3(0, baseY + bs.H + bs.CH * 0.5f, bs.CZ), new Vector3(wid * 0.88f, bs.CH, bs.CL), mGlass);
            Cube(root, "Roof", new Vector3(0, baseY + bs.H + bs.CH + 0.02f, bs.CZ), new Vector3(wid * 0.86f, 0.05f, bs.CL * 0.8f), mBody);
            Cube(root, "Hood", new Vector3(0, baseY + bs.H + 0.02f, len * 0.3f), new Vector3(wid * 0.92f, 0.04f, len * 0.28f), mBody);
            Cube(root, "Trunk", new Vector3(0, baseY + bs.H + 0.02f, -len * 0.38f), new Vector3(wid * 0.92f, 0.04f, len * 0.2f), mBody);
            // lampu belakang
            var mTail = Mats.Get("T_LightStrip", new Color(1f, .05f, .05f), 1f, 1.2f, 0f, 0f);
            Cube(root, "TailL", new Vector3(-hw * 0.6f, baseY + bs.H * 0.75f, -len * 0.5f - 0.01f), new Vector3(wid * 0.25f, 0.12f, 0.04f), mTail);
            Cube(root, "TailR", new Vector3(hw * 0.6f, baseY + bs.H * 0.75f, -len * 0.5f - 0.01f), new Vector3(wid * 0.25f, 0.12f, 0.04f), mTail);
            // lampu depan (tier = warna & ukuran)
            int hl = T(Slot.Headlights); Color hc = hl == 0 ? new Color(1f, .95f, .8f) : (hl == 1 ? new Color(.9f, .95f, 1f) : (hl == 2 ? new Color(.6f, .85f, 1f) : new Color(.7f, 1f, .9f)));
            var mHead = Mats.Get("T_LightStrip", hc, 1f, 1.4f, 0f, 0f);
            Cube(root, "HeadL", new Vector3(-hw * 0.62f, baseY + bs.H * 0.7f, len * 0.5f + 0.01f), new Vector3(wid * (0.2f + 0.03f * hl), 0.1f + 0.015f * hl, 0.05f), mHead);
            Cube(root, "HeadR", new Vector3(hw * 0.62f, baseY + bs.H * 0.7f, len * 0.5f + 0.01f), new Vector3(wid * (0.2f + 0.03f * hl), 0.1f + 0.015f * hl, 0.05f), mHead);
            if (hl >= 3) Cube(root, "DRL", new Vector3(0, baseY + bs.H * 0.7f, len * 0.5f + 0.01f), new Vector3(wid * 0.7f, 0.03f, 0.04f), mHead);
            // roda (velg, ban, kaliper rem)
            int wt = T(Slot.Wheels), tt = T(Slot.Tires), bt = T(Slot.Brakes);
            float wr = 0.32f + 0.018f * wt + (car.Body == Body.Suv ? 0.05f : 0f), ww = 0.24f + 0.02f * tt;
            Color calCol = bt == 0 ? new Color(.25f, .25f, .27f) : (bt == 1 ? new Color(.9f, .1f, .1f) : (bt == 2 ? new Color(1f, .8f, .1f) : (bt == 3 ? new Color(.1f, .6f, 1f) : new Color(.9f, .3f, 1f))));
            var mRim = wt == 0 ? mMetal : (wt >= 3 ? Mats.Get("T_Metal", new Color(1f, .75f, .25f), 1f, 0.2f, 0.4f, 2f) : Mats.Get("T_Metal", new Color(.95f, .95f, 1f), 1f, 0f, 0.4f, 1.8f));
            var mCal = Mats.Get("T_Metal", calCol, 1f, bt >= 4 ? 0.6f : 0f, 0.2f, 1f);
            Transform W(string n, float x, float z)
            {
                var piv = new GameObject(n).transform; piv.SetParent(root, false); piv.localPosition = new Vector3(x, wr + 0.02f + St.Height * 0.3f, z);
                Cyl(piv, "Tire", Vector3.zero, new Vector3(wr * 2f, ww * 0.5f, wr * 2f), mTire, new Vector3(0, 0, 90));
                float sgn = x < 0 ? -1f : 1f;
                Cyl(piv, "Rim", new Vector3(sgn * (ww * 0.5f - 0.01f), 0, 0), new Vector3(wr * 1.3f, 0.02f, wr * 1.3f), mRim, new Vector3(0, 0, 90));
                for (int k = 0; k < 3; k++) Cube(piv, "Spoke", new Vector3(sgn * (ww * 0.5f), 0, 0), new Vector3(0.02f, wr * 1.25f, 0.045f), mRim, new Vector3(k * 60f, 0, 0));
                Cube(root, n + "Cal", new Vector3(x - sgn * 0.0f * 0, wr + 0.02f + wr * 0.45f, z), new Vector3(ww * 0.55f, wr * 0.35f, wr * 0.5f), mCal);
                return piv;
            }
            float wx = hw - ww * 0.5f + 0.04f; float wz = len * 0.32f;
            wheelFL = W("FL", -wx, wz); wheelFR = W("FR", wx, wz); wheelRL = W("RL", -wx, -wz); wheelRR = W("RR", wx, -wz);
            // spion
            int mt = T(Slot.Mirror); var mMir = mt >= 3 ? mCarbon : mBody;
            for (int s2 = -1; s2 <= 1; s2 += 2)
            {
                float ms = 0.12f + 0.025f * mt;
                Cube(root, "Mirror", new Vector3(s2 * (wid * 0.5f + ms * 0.5f), baseY + bs.H + 0.05f, bs.CZ + bs.CL * 0.45f), new Vector3(ms, ms * 0.7f, 0.16f), mMir);
                if (mt >= 1) Cube(root, "MirrorArm", new Vector3(s2 * (wid * 0.5f - 0.02f), baseY + bs.H + 0.03f, bs.CZ + bs.CL * 0.45f), new Vector3(0.12f, 0.03f, 0.05f), mDark);
                if (mt >= 4) Cube(root, "MirrorCam", new Vector3(s2 * (wid * 0.5f + ms), baseY + bs.H + 0.05f, bs.CZ + bs.CL * 0.45f + 0.09f), new Vector3(0.04f, 0.04f, 0.04f), Mats.Get("T_LightStrip", new Color(.3f, .8f, 1f), 1f, 1.5f, 0f, 0f));
            }
            // bumper depan (splitter)
            int fb = T(Slot.FrontBumper); var mFb = fb >= 3 ? mCarbon : (fb >= 1 ? mDark : mBody);
            Cube(root, "FBumper", new Vector3(0, baseY + 0.06f, len * 0.5f + 0.02f + 0.03f * fb), new Vector3(wid * (0.98f + 0.01f * fb), 0.12f + 0.01f * fb, 0.1f + 0.06f * fb), fb == 0 ? mBody : mFb);
            if (fb >= 2) Cube(root, "FSplitter", new Vector3(0, baseY - 0.02f, len * 0.5f + 0.12f + 0.03f * fb), new Vector3(wid * 1.05f, 0.025f, 0.28f + 0.05f * fb), mCarbon);
            // bumper belakang + diffuser
            int rb = T(Slot.RearBumper); var mRb = rb >= 3 ? mCarbon : (rb >= 1 ? mDark : mBody);
            Cube(root, "RBumper", new Vector3(0, baseY + 0.06f, -len * 0.5f - 0.02f - 0.02f * rb), new Vector3(wid * 0.98f, 0.12f, 0.1f + 0.04f * rb), rb == 0 ? mBody : mRb);
            if (rb >= 2) for (int f2 = -2; f2 <= 2; f2++) Cube(root, "Fin", new Vector3(f2 * wid * 0.12f, baseY + 0.03f, -len * 0.5f - 0.12f), new Vector3(0.03f, 0.14f, 0.3f), mCarbon);
            // spoiler
            int sp = T(Slot.Spoiler); float zr = -len * 0.5f + 0.2f;
            if (sp > 0)
            {
                float ww2 = wid * (0.7f + 0.07f * sp), hh = baseY + bs.H + 0.1f + 0.07f * sp; var mSp = sp >= 3 ? mCarbon : mBody;
                if (sp == 1) Cube(root, "Duck", new Vector3(0, baseY + bs.H + 0.05f, zr - 0.1f), new Vector3(wid * 0.8f, 0.04f, 0.16f), mSp);
                else
                {
                    Cube(root, "Wing", new Vector3(0, hh, zr - 0.15f), new Vector3(ww2, 0.04f, 0.3f + 0.04f * sp), mSp, new Vector3(-4f + 0, 0, 0));
                    Cube(root, "StandL", new Vector3(-ww2 * 0.3f, hh - 0.08f, zr - 0.15f), new Vector3(0.05f, 0.22f, 0.08f), mDark);
                    Cube(root, "StandR", new Vector3(ww2 * 0.3f, hh - 0.08f, zr - 0.15f), new Vector3(0.05f, 0.22f, 0.08f), mDark);
                    if (sp >= 4) { Cube(root, "EndL", new Vector3(-ww2 * 0.5f, hh + 0.02f, zr - 0.15f), new Vector3(0.03f, 0.18f, 0.42f), mDark); Cube(root, "EndR", new Vector3(ww2 * 0.5f, hh + 0.02f, zr - 0.15f), new Vector3(0.03f, 0.18f, 0.42f), mDark); }
                }
            }
            // side skirt
            int sk = T(Slot.SideSkirt);
            if (sk > 0) for (int s2 = -1; s2 <= 1; s2 += 2) Cube(root, "Skirt", new Vector3(s2 * (wid * 0.5f + 0.01f + 0.01f * sk), baseY + 0.03f, 0), new Vector3(0.04f + 0.015f * sk, 0.08f + 0.01f * sk, len * 0.45f), sk >= 3 ? mCarbon : mDark);
            // kap mesin (scoop / vent)
            int hd = T(Slot.Hood);
            if (hd > 0)
            {
                var mH = hd >= 3 ? mCarbon : mBody;
                Cube(root, "Scoop", new Vector3(0, baseY + bs.H + 0.08f, len * 0.3f), new Vector3(wid * 0.3f, 0.12f, len * 0.14f), mH);
                if (hd >= 4) { Cube(root, "VentL", new Vector3(-wid * 0.28f, baseY + bs.H + 0.05f, len * 0.3f), new Vector3(wid * 0.1f, 0.03f, len * 0.12f), Mats.Get("T_LightStrip", new Color(1f, .4f, .1f), 1f, 1f, 0f, 0f)); Cube(root, "VentR", new Vector3(wid * 0.28f, baseY + bs.H + 0.05f, len * 0.3f), new Vector3(wid * 0.1f, 0.03f, len * 0.12f), Mats.Get("T_LightStrip", new Color(1f, .4f, .1f), 1f, 1f, 0f, 0f)); }
            }
            // knalpot
            int ex = T(Slot.Exhaust); int pipes = ex >= 4 ? 2 : 1; var mEx = ex >= 3 ? Mats.Get("T_Metal", new Color(.6f, .45f, .9f), 1f, 0.3f, 0.5f, 2f) : mMetal;
            for (int p = 0; p < pipes; p++)
            {
                float px = pipes == 1 ? wid * 0.28f : (p == 0 ? -wid * 0.3f : wid * 0.3f);
                Cyl(root, "Pipe", new Vector3(px, baseY + 0.07f, -len * 0.5f - 0.06f), new Vector3(0.1f + 0.015f * ex, 0.08f, 0.1f + 0.015f * ex), mEx, new Vector3(90, 0, 0));
                if (pipes == 2 && p == 1) Cyl(root, "Pipe2", new Vector3(px + 0.18f, baseY + 0.07f, -len * 0.5f - 0.06f), new Vector3(0.1f + 0.015f * ex, 0.08f, 0.1f + 0.015f * ex), mEx, new Vector3(90, 0, 0));
            }
            // nyala nitro
            var mFlame = Mats.Get("T_LightStrip", new Color(.3f, .7f, 1f), 1f, 2.2f, 0f, 0f);
            var fl = Sph(root, "Flame", new Vector3(0, baseY + 0.1f, -len * 0.5f - 0.7f), new Vector3(0.22f, 0.22f, 1.2f), mFlame); flame = fl.transform; flame.gameObject.SetActive(false);
            // tabung nitro
            int nt = T(Slot.NitroTank);
            if (nt > 0)
            {
                var mN = Mats.Get("T_Metal", new Color(.2f, .55f, 1f), 1f, 0.2f, 0.4f, 1.5f);
                Cyl(root, "Tank", new Vector3(0, baseY + bs.H + 0.12f, bs.CZ - bs.CL * 0.5f + 0.1f), new Vector3(0.16f, 0.36f, 0.16f), mN, new Vector3(0, 0, 90));
                if (nt >= 4) Cyl(root, "Tank2", new Vector3(0, baseY + bs.H + 0.25f, bs.CZ - bs.CL * 0.5f + 0.1f), new Vector3(0.16f, 0.36f, 0.16f), mN, new Vector3(0, 0, 90));
            }
            // underglow (lampu dasar) untuk lampu tier tinggi
            if (hl >= 3) Cube(root, "Underglow", new Vector3(0, 0.12f + St.Height, 0), new Vector3(wid * 0.9f, 0.02f, len * 0.9f), Mats.Get("T_LightStrip", new Color(.2f, .9f, 1f), 1f, 1.5f, 0f, 0f));
            // suara mesin
            if (eng == null) { eng = gameObject.AddComponent<AudioSource>(); eng.loop = true; eng.spatialBlend = 0f; eng.playOnAwake = false; }
            string[] en = { "S_Eng_I4", "S_Eng_V6", "S_Eng_V8", "S_Eng_Rotary", "S_Eng_Diesel", "S_Eng_Electric" };
            var clip = Resources.Load<AudioClip>("Audio/" + en[Mathf.Clamp(St.Sound, 0, 5)]); eng.clip = clip; eng.volume = 0f; if (clip != null && !eng.isPlaying) eng.Play();
            wheelSpin = 0;
        }

        // ---------------------------------------------------------------- penempatan
        public void PlaceOnTrack(Track t, float s, float lateral)
        {
            Trk = t; Vector3 p, tn, r; t.SampleAt(s, out p, out tn, out r);
            Vector3 pos = p + r * lateral; transform.position = pos; curY = pos.y;
            Yaw = Mathf.Atan2(tn.x, tn.z) * Mathf.Rad2Deg; Speed = 0; Vel = Vector2.zero; Hint = Mathf.Clamp(Mathf.RoundToInt(t.WrapS(s) / t.Sp), 0, t.N - 1);
            S = t.WrapS(s); PrevS = S; Progress = s - t.StartS; if (t.Closed && s < 0) Progress = s; Lat = lateral; Finished = false; Place = 0; CheckpointsHit = 0;
            NitroLeft = St.Nitro; transform.rotation = Quaternion.Euler(0, Yaw, 0);
        }

        public void SetVisible(bool v) { if (root != null) root.gameObject.SetActive(v); }
        public float HalfLen { get { return len * 0.5f; } }
        public float HalfWid { get { return wid * 0.5f; } }

        // ---------------------------------------------------------------- fisika
        public void Step(float dt, bool racing)
        {
            if (Trk == null) return;
            float topMs = St.Top / 3.6f; float acc = St.Accel;
            Nitroing = NitroOn && NitroLeft > 0f && Throttle > 0.1f && racing;
            if (Nitroing) { NitroLeft -= dt; topMs *= 1.28f; acc *= 1.9f; }
            if (IsAI) topMs = Mathf.Min(topMs, AiTopMs > 0 ? AiTopMs * AiMul : topMs);
            // off-road
            bool offRoad = !Trk.Enclosed && Mathf.Abs(Lat) > Trk.Half + 0.7f;
            if (offRoad) { topMs *= 0.5f; }
            Vector2 fwd = new Vector2(Mathf.Sin(Yaw * Mathf.Deg2Rad), Mathf.Cos(Yaw * Mathf.Deg2Rad));
            float vlong = Vector2.Dot(Vel, fwd);
            // setir: ubah arah hadap dulu; kecepatan dunia tetap -> muncul slip lateral (drift)
            float sp = Mathf.Abs(vlong);
            float yawRate = Steer * 105f * St.Handling * Mathf.Clamp01(sp / 7f) / (1f + sp / 42f);
            if (Handbrake) yawRate *= 1.45f;
            if (vlong < 0) yawRate = -yawRate;
            Yaw += yawRate * dt;
            fwd = new Vector2(Mathf.Sin(Yaw * Mathf.Deg2Rad), Mathf.Cos(Yaw * Mathf.Deg2Rad)); Vector2 rgt = new Vector2(fwd.y, -fwd.x);
            vlong = Vector2.Dot(Vel, fwd); float vlat = Vector2.Dot(Vel, rgt);
            // gas / rem
            if (racing)
            {
                float t = Mathf.Clamp01(Throttle);
                if (t > 0.01f) { float f = Mathf.Clamp01(1f - Mathf.Pow(Mathf.Max(0f, vlong) / topMs, 2.4f)); vlong += acc * t * f * dt; }
                if (Brake > 0.01f) { if (vlong > 0.5f) vlong -= St.Brake * Brake * dt; else vlong -= acc * 0.5f * Brake * dt; }
                if (t < 0.01f && Brake < 0.01f) vlong -= Mathf.Sign(vlong) * Mathf.Min(Mathf.Abs(vlong), 1.6f * dt + vlong * vlong * 0.0006f * dt);
                if (Handbrake) vlong -= Mathf.Sign(vlong) * Mathf.Min(Mathf.Abs(vlong), 5f * dt);
            }
            else vlong -= Mathf.Sign(vlong) * Mathf.Min(Mathf.Abs(vlong), 12f * dt);
            if (vlong > topMs) vlong = Mathf.Lerp(vlong, topMs, 4f * dt);
            if (offRoad) vlong -= Mathf.Sign(vlong) * Mathf.Min(Mathf.Abs(vlong), 6f * dt);
            vlong = Mathf.Max(vlong, -8f);
            // grip lateral
            float gripK = (8.5f * St.Grip) * (Handbrake ? 0.22f : 1f) / (1f + sp / 120f);
            if (offRoad) gripK *= 0.6f;
            float slip = Mathf.Abs(vlat);
            vlat *= Mathf.Exp(-gripK * dt);
            Drifting = slip > 4.5f && sp > 8f;
            // rekonstruksi
            Vel = fwd * vlong + rgt * vlat; Speed = vlong;
            Vector3 np = transform.position + new Vector3(Vel.x, 0, Vel.y) * dt;
            // posisi di lintasan
            float s, lat, h; Vector3 tn; Trk.Query(np, ref Hint, out s, out lat, out h, out tn);
            float lim = Trk.Limit - 0.9f; HitWall = false;
            if (Mathf.Abs(lat) > lim)
            {
                float over = Mathf.Abs(lat) - lim; Vector3 rt = new Vector3(tn.z, 0, -tn.x); float sg = Mathf.Sign(lat);
                np -= rt * sg * over; Vector2 nrm = new Vector2(-rt.x * sg, -rt.z * sg);
                float into = Vector2.Dot(Vel, -nrm); if (into > 0) { Vel += nrm * into * 1.4f; float keep = Mathf.Clamp01(1f - into * 0.035f); Vel *= Mathf.Max(0.6f, keep); if (into > 6f) { HitWall = true; WallHitTimer = 0.4f; } }
                Vector2 f2 = new Vector2(Mathf.Sin(Yaw * Mathf.Deg2Rad), Mathf.Cos(Yaw * Mathf.Deg2Rad)); Speed = Vector2.Dot(Vel, f2);
                lat = Mathf.Sign(lat) * lim;
            }
            WallHitTimer = Mathf.Max(0, WallHitTimer - dt);
            Lat = lat; S = s;
            // progress (unwrap)
            float d = s - PrevS; if (Trk.Closed) { if (d < -Trk.Total * 0.5f) d += Trk.Total; else if (d > Trk.Total * 0.5f) d -= Trk.Total; }
            Progress += d; PrevS = s;
            // tinggi & kemiringan
            float targetY = h - Trk.SurfaceDrop(Mathf.Abs(lat));
            curY = Mathf.Lerp(curY, targetY, 1f - Mathf.Exp(-18f * dt)); np.y = curY;
            Vector3 pa, ta, ra; Trk.SampleAt(s + 2.5f, out pa, out ta, out ra); Vector3 pb, tb, rb2; Trk.SampleAt(s - 2.5f, out pb, out tb, out rb2);
            float targetPitch = -Mathf.Atan2(pa.y - pb.y, 5f) * Mathf.Rad2Deg; pitch = Mathf.Lerp(pitch, targetPitch, 1f - Mathf.Exp(-10f * dt));
            roll = Mathf.Lerp(roll, -Steer * Mathf.Clamp01(sp / 30f) * 3.5f - vlat * 0.25f, 1f - Mathf.Exp(-8f * dt));
            transform.position = np; transform.rotation = Quaternion.Euler(pitch, Yaw, roll);
            // roda
            wheelSpin += vlong / 0.35f * dt * Mathf.Rad2Deg;
            if (wheelFL != null)
            {
                Quaternion sp2 = Quaternion.Euler(wheelSpin, 0, 0); Quaternion st = Quaternion.Euler(0, Steer * 25f, 0);
                wheelFL.localRotation = st * sp2; wheelFR.localRotation = st * sp2; wheelRL.localRotation = sp2; wheelRR.localRotation = sp2;
            }
            if (flame != null) { flame.gameObject.SetActive(Nitroing); if (Nitroing) flame.localScale = new Vector3(0.22f, 0.22f, 1.0f + 0.4f * Mathf.Sin(Time.time * 60f)); }
            // rpm 6 gigi
            float frac = Mathf.Clamp01(Mathf.Abs(vlong) / Mathf.Max(1f, St.Top / 3.6f)); float gs = frac * 6f; int g = Mathf.Clamp(Mathf.FloorToInt(gs), 0, 5); Gear = g + 1; float inG = gs - g;
            float rpmT = g == 0 ? Mathf.Lerp(St.Idle, St.Redline, inG) : Mathf.Lerp(St.Redline * 0.55f, St.Redline, inG);
            if (Throttle < 0.05f) rpmT = Mathf.Lerp(St.Idle, rpmT, 0.55f);
            Rpm = Mathf.Lerp(Rpm, Mathf.Max(St.Idle, rpmT), 1f - Mathf.Exp(-9f * dt));
        }

        void Update()
        {
            if (eng != null && eng.clip != null)
            {
                float f = Mathf.InverseLerp(St.Idle, St.Redline, Rpm);
                eng.pitch = Mathf.Lerp(0.55f, 1.9f, f); float v = Muted ? 0f : (IsPlayer ? 0.55f : Mathf.Clamp01(1f - Vector3.Distance(transform.position, Game.I.CamPos) / 70f) * 0.35f);
                eng.volume = Mathf.Lerp(eng.volume, v * Save.D.Sfx, 10f * Time.deltaTime);
            }
        }
        public void SilenceNow() { if (eng != null) eng.volume = 0; Muted = true; }
    }
}

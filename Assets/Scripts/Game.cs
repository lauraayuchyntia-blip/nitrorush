using System.Collections.Generic;
using UnityEngine;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

namespace NitroRush
{
    public enum GState { Menu, Countdown, Racing, Paused, Finished }
    public class RaceResult { public bool Won; public int Place, Stars, Coins, Diamonds; public float Time; public bool NewBest, FirstClear, TimeOut; }

    public class Game : MonoBehaviour
    {
        public static Game I;
        public static Color FogColor = new Color(.5f, .6f, .8f); public static float FogDensity = 0.004f;
        public GState State = GState.Menu;
        public Camera Cam; public Vector3 CamPos { get { return Cam != null ? Cam.transform.position : Vector3.zero; } }
        public Track Trk; public Vehicle Player; public List<Vehicle> Cars = new List<Vehicle>();
        public Vehicle Showroom; GameObject showRoot;
        public LevelSpec Spec; public RaceResult Result;
        public float RaceTime, TimeLeft, CountT, FinishWait, BonusFlash; public int CountShown = 4;
        public int PlayerPlace = 1, Lap = 1; public float FinishDist, CpInterval; public bool WrongWay; float wrongT;
        public int PendingArea, PendingLevel;
        AudioSource music, sfx; readonly Dictionary<string, AudioClip> clips = new Dictionary<string, AudioClip>();
        float camYaw, camFov = 65f; Vector3 camVel; float menuOrbit; Vector2 origRes;
        public bool GarageView;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Boot() { if (I != null) return; var g = new GameObject("NitroGame"); DontDestroyOnLoad(g); g.AddComponent<Game>(); }

        void Awake()
        {
            I = this; Save.Load();
            Screen.orientation = ScreenOrientation.LandscapeLeft; Screen.autorotateToPortrait = false; Screen.autorotateToPortraitUpsideDown = false; Screen.autorotateToLandscapeLeft = true; Screen.autorotateToLandscapeRight = true;
            Screen.sleepTimeout = SleepTimeout.NeverSleep; origRes = new Vector2(Screen.width, Screen.height);
            var cg = new GameObject("Camera"); cg.transform.SetParent(transform); Cam = cg.AddComponent<Camera>(); cg.AddComponent<AudioListener>();
            Cam.clearFlags = CameraClearFlags.Skybox; Cam.nearClipPlane = 0.3f; Cam.farClipPlane = 700f; Cam.fieldOfView = 65f; Cam.allowMSAA = false; Cam.allowHDR = false;
            music = gameObject.AddComponent<AudioSource>(); music.loop = true; music.clip = Clip("S_Music_Loop"); music.spatialBlend = 0f;
            sfx = gameObject.AddComponent<AudioSource>(); sfx.spatialBlend = 0f;
            ApplySettings();
            var uiObj = new GameObject("UI"); uiObj.transform.SetParent(transform); uiObj.AddComponent<GameUI>();
            EnterMenu();
        }

        public AudioClip Clip(string n) { AudioClip c; if (!clips.TryGetValue(n, out c)) { c = Resources.Load<AudioClip>("Audio/" + n); clips[n] = c; } return c; }
        public void Sfx(string n, float vol = 1f) { var c = Clip(n); if (c != null && sfx != null) sfx.PlayOneShot(c, vol * Save.D.Sfx); }

        public void ApplySettings()
        {
            var d = Save.D; Application.targetFrameRate = d.Fps; QualitySettings.vSyncCount = 0; QualitySettings.shadows = ShadowQuality.Disable;
            QualitySettings.antiAliasing = 0; QualitySettings.anisotropicFiltering = AnisotropicFiltering.Disable; QualitySettings.skinWeights = SkinWeights.OneBone;
            float[] sc = { 0.6f, 0.8f, 1f }; float k = sc[Mathf.Clamp(d.ResScale, 0, 2)];
#if !UNITY_EDITOR
            int w = Mathf.RoundToInt(origRes.x * k), h = Mathf.RoundToInt(origRes.y * k); if (Screen.width != w) Screen.SetResolution(w, h, true);
#endif
            if (music != null) { music.volume = d.Music * 0.5f; if (!music.isPlaying && d.Music > 0.01f && music.clip != null) music.Play(); if (d.Music <= 0.01f) music.Stop(); }
        }
        int SceneryCount { get { return Save.D.Scenery ? (Save.D.Quality == 0 ? 0 : (Save.D.Quality == 1 ? 70 : 150)) : 0; } }

        // -------------------------------------------------------------- lingkungan
        void SetEnv(Color sky, Color top, Color bottom, float fogDens)
        {
            FogColor = sky; FogDensity = fogDens; Shader.SetGlobalColor("_NFogCol", sky); Shader.SetGlobalFloat("_NFogDens", fogDens);
            var sh = Resources.Load<Shader>("Shaders/NitroSky"); if (sh == null) sh = Shader.Find("Nitro/Sky"); var m = new Material(sh); m.SetColor("_Top", top); m.SetColor("_Horizon", sky); m.SetColor("_Bottom", bottom); RenderSettings.skybox = m;
            Cam.backgroundColor = sky;
        }

        void ClearRace()
        {
            foreach (var v in Cars) if (v != null) Destroy(v.gameObject); Cars.Clear(); Player = null;
            if (Trk != null) { Destroy(Trk.gameObject); Trk = null; }
        }

        // -------------------------------------------------------------- menu / showroom
        public void EnterMenu()
        {
            ClearRace(); State = GState.Menu; Time.timeScale = 1f;
            SetEnv(new Color(.09f, .10f, .16f), new Color(.04f, .05f, .10f), new Color(.02f, .02f, .04f), 0.02f);
            if (showRoot == null)
            {
                showRoot = new GameObject("Showroom");
                var floor = new GameObject("Floor"); floor.transform.SetParent(showRoot.transform, false); floor.transform.localScale = new Vector3(9f, 0.05f, 9f);
                floor.AddComponent<MeshFilter>().sharedMesh = Track.GetPrim(PrimitiveType.Cylinder); floor.AddComponent<MeshRenderer>().sharedMaterial = Mats.Get("T_Carbon", new Color(.5f, .5f, .6f), 6f, 0f, 0.4f, 1f);
                var ring = new GameObject("Ring"); ring.transform.SetParent(showRoot.transform, false); ring.transform.localPosition = new Vector3(0, 0.03f, 0); ring.transform.localScale = new Vector3(9.4f, 0.03f, 9.4f);
                ring.AddComponent<MeshFilter>().sharedMesh = Track.GetPrim(PrimitiveType.Cylinder); ring.AddComponent<MeshRenderer>().sharedMaterial = Mats.Get("T_LightStrip", new Color(.2f, .8f, 1f), 1f, 1.5f, 0f, 0f);
                floor.transform.localPosition = new Vector3(0, 0.0f, 0);
                var cg = new GameObject("Car"); cg.transform.SetParent(showRoot.transform, false); Showroom = cg.AddComponent<Vehicle>(); Showroom.Muted = true;
                Showroom.Build(Save.Current, false);
            }
            showRoot.transform.position = new Vector3(0, -500f, 0); showRoot.SetActive(true); RefreshShowroom();
            if (GameUI.I != null) GameUI.I.Go(UIScreen.Main);
        }

        public void RefreshShowroom() { if (Showroom == null) return; Showroom.Setup = Save.Current; Showroom.BodyColor = Save.Current.Paint > 0 ? Catalog.Paints[Save.Current.Paint] : Catalog.FindCar(Save.Current.CarId).Col; Showroom.RefreshVisual(); Showroom.SilenceNow(); }

        // -------------------------------------------------------------- mulai balapan
        public void StartRace(int area, int level)
        {
            ClearRace(); Spec = Catalog.MakeLevel(area, level); var A = Catalog.Areas[area];
            if (showRoot != null) showRoot.SetActive(false);
            Color sky = A.Sky; Color top = A.Enclosed ? A.Sky : new Color(.15f, .4f, .85f); Color bottom = A.Enclosed ? A.Sky * 0.5f : new Color(.35f, .4f, .35f);
            SetEnv(A.Enclosed ? A.Sky : new Color(.62f, .78f, .95f), top, bottom, A.Enclosed ? 0.014f : 0.0035f);
            var tg = new GameObject("Track"); Trk = tg.AddComponent<Track>(); Trk.Generate(Spec); Trk.BuildVisual(A.Enclosed ? 0 : SceneryCount);
            // player
            var pg = new GameObject("Player"); Player = pg.AddComponent<Vehicle>(); Player.IsPlayer = true; Player.Build(Save.Current, false); Player.Label = "KAMU";
            Cars.Add(Player);
            // AI
            var order = new List<CarDef>(Catalog.Cars); order.Sort((a, b) => a.Top.CompareTo(b.Top));
            CarDef aiCar = order[order.Count - 1]; foreach (var c in order) if (c.Top * 1.08f >= Spec.AiTop) { aiCar = c; break; }
            float maxMs = 0; var rr = new Catalog.Rng(Spec.Seed + 5);
            for (int i = 0; i < Spec.NumAI; i++)
            {
                var ag = new GameObject("AI" + i); var v = ag.AddComponent<Vehicle>(); var cd = order[Mathf.Clamp(order.IndexOf(aiCar) - (i % 3 == 2 ? 1 : 0), 0, order.Count - 1)];
                var su = Catalog.StockSetup(cd.Id); v.Build(su, true, Spec.Seed + i); v.IsAI = true; v.Label = "BOT " + (i + 1);
                v.AiTopMs = Spec.AiTop * Mathf.Lerp(0.90f, 1.0f, rr.F()) / 3.6f; v.AiLane = rr.R(-0.35f, 0.35f) * Trk.Half; v.AiMul = 1f; maxMs = Mathf.Max(maxMs, v.AiTopMs); Cars.Add(v);
            }
            Trk.BuildSafeSpeed(maxMs * 1.05f, Mathf.Lerp(0.75f, 1.15f, Spec.AiSkill));
            // grid
            float gs = Trk.StartS - 6f; int n = Cars.Count; var order2 = new List<Vehicle>(Cars); order2.Reverse();
            for (int i = 0; i < n; i++)
            {
                int row = i / 2, col = i % 2; float s = Trk.StartS - 6f - row * 7f; float lat = (col == 0 ? -1f : 1f) * Trk.Half * 0.28f;
                Cars[n - 1 - i].PlaceOnTrack(Trk, s, lat); Cars[n - 1 - i].Muted = false;
            }
            Player.PlaceOnTrack(Trk, Trk.StartS - 6f - ((n - 1) / 2) * 7f, (n - 1) % 2 == 0 ? -Trk.Half * 0.28f : Trk.Half * 0.28f); // pemain di baris paling belakang
            foreach (var c in Cars) { c.Throttle = 0; c.Brake = 0; c.Steer = 0; c.Step(0.0001f, false); }
            FinishDist = Trk.Closed ? Spec.Laps * Trk.Total : Trk.Total - Trk.StartS - 8f;
            CpInterval = FinishDist / 8f; RaceTime = 0; TimeLeft = Spec.Mode == RaceMode.TimeAttack ? Spec.Par * 0.45f : 0f; Lap = 1; WrongWay = false; BonusFlash = 0;
            State = GState.Countdown; CountT = 3.99f; CountShown = 4; camYaw = Player.Yaw; SnapCamera(); Result = null;
            GameUI.I.Go(UIScreen.Hud);
        }
        public void Restart() { StartRace(Spec.Area, Spec.Level); }
        public void Pause(bool p) { if (State == GState.Racing && p) { State = GState.Paused; GameUI.I.Go(UIScreen.Pause); foreach (var c in Cars) c.Muted = true; } else if (State == GState.Paused && !p) { State = GState.Racing; GameUI.I.Go(UIScreen.Hud); foreach (var c in Cars) c.Muted = false; } }
        void OnApplicationPause(bool paused) { if (paused && State == GState.Racing) Pause(true); }

        // -------------------------------------------------------------- input
        public static class Inp
        {
            public static float KeySteer() { float s = 0;
#if ENABLE_INPUT_SYSTEM
                var k = Keyboard.current; if (k == null) return 0; if (k.leftArrowKey.isPressed || k.aKey.isPressed) s -= 1; if (k.rightArrowKey.isPressed || k.dKey.isPressed) s += 1;
#elif ENABLE_LEGACY_INPUT_MANAGER
                if (Input.GetKey(KeyCode.LeftArrow) || Input.GetKey(KeyCode.A)) s -= 1; if (Input.GetKey(KeyCode.RightArrow) || Input.GetKey(KeyCode.D)) s += 1;
#endif
                return s; }
            public static bool Key(int what) // 0 gas 1 rem 2 drift 3 nitro 4 pause
            {
#if ENABLE_INPUT_SYSTEM
                var k = Keyboard.current; if (k == null) return false;
                switch (what) { case 0: return k.upArrowKey.isPressed || k.wKey.isPressed; case 1: return k.downArrowKey.isPressed || k.sKey.isPressed; case 2: return k.spaceKey.isPressed; case 3: return k.leftShiftKey.isPressed; default: return k.escapeKey.wasPressedThisFrame; }
#elif ENABLE_LEGACY_INPUT_MANAGER
                switch (what) { case 0: return Input.GetKey(KeyCode.UpArrow) || Input.GetKey(KeyCode.W); case 1: return Input.GetKey(KeyCode.DownArrow) || Input.GetKey(KeyCode.S); case 2: return Input.GetKey(KeyCode.Space); case 3: return Input.GetKey(KeyCode.LeftShift); default: return Input.GetKeyDown(KeyCode.Escape); }
#else
                return false;
#endif
            }
            public static float Tilt()
            {
#if ENABLE_INPUT_SYSTEM
                var a = Accelerometer.current; if (a == null) return 0; if (!a.enabled) InputSystem.EnableDevice(a); float y = a.acceleration.ReadValue().y; return (Screen.orientation == ScreenOrientation.LandscapeRight ? 1f : -1f) * y;
#elif ENABLE_LEGACY_INPUT_MANAGER
                return (Screen.orientation == ScreenOrientation.LandscapeRight ? 1f : -1f) * Input.acceleration.y;
#else
                return 0;
#endif
            }
        }

        void ReadPlayerInput()
        {
            var p = Player; var T = GameUI.Touch;
            float steer = 0;
            if (Save.D.Tilt) steer = Mathf.Clamp(Inp.Tilt() * 2.6f, -1f, 1f); else steer = (T.Right ? 1f : 0f) - (T.Left ? 1f : 0f);
            steer += Inp.KeySteer(); p.Steer = Mathf.MoveTowards(p.Steer, Mathf.Clamp(steer, -1f, 1f), 6f * Time.deltaTime * (Mathf.Abs(steer) > 0.01f ? 1f : 1.6f));
            p.Throttle = (T.Gas || Inp.Key(0)) ? 1f : 0f; p.Brake = (T.Brake || Inp.Key(1)) ? 1f : 0f; p.Handbrake = T.Drift || Inp.Key(2);
            p.NitroOn = T.Nitro || Inp.Key(3) || (Save.D.AutoNitro && p.Throttle > 0 && Mathf.Abs(p.Steer) < 0.2f);
            if (Inp.Key(4)) Pause(true);
        }

        // -------------------------------------------------------------- AI
        void AiDrive(Vehicle v)
        {
            float look = 9f + Mathf.Max(0, v.Speed) * 0.5f; Vector3 p, t, r; Trk.SampleAt(v.S + look, out p, out t, out r);
            float lane = v.AiLane;
            foreach (var o in Cars)
            {
                if (o == v) continue; float ds = o.Progress - v.Progress; if (ds > 1f && ds < 16f && Mathf.Abs(o.Lat - v.Lat) < 2.4f) { float side = (v.Lat >= o.Lat ? 1f : -1f); lane = Mathf.Clamp(o.Lat + side * 2.8f, -Trk.Half * 0.8f, Trk.Half * 0.8f); }
            }
            Vector3 target = p + r * lane; Vector3 to = target - v.transform.position; to.y = 0;
            float desired = Mathf.Atan2(to.x, to.z) * Mathf.Rad2Deg; float err = Mathf.DeltaAngle(v.Yaw, desired);
            float steer = Mathf.Clamp(err / 20f, -1f, 1f); v.Steer = Mathf.MoveTowards(v.Steer, steer, 8f * Time.deltaTime);
            float safe = Trk.SafeAt(v.S + 8f + Mathf.Max(0, v.Speed) * 0.8f); float skill = Spec.AiSkill; float tgt = Mathf.Min(v.AiTopMs * v.AiMul, safe * Mathf.Lerp(0.85f, 1.02f, skill));
            if (v.Speed < tgt) { v.Throttle = 1f; v.Brake = 0f; } else { v.Throttle = 0f; v.Brake = Mathf.Clamp01((v.Speed - tgt) / 7f); }
            v.Handbrake = false; v.NitroOn = skill > 0.6f && v.Throttle > 0 && Mathf.Abs(v.Steer) < 0.1f && v.NitroLeft > 1f && Random.value < 0.01f ? true : v.NitroOn && v.NitroLeft > 0f && Mathf.Abs(v.Steer) < 0.15f;
            if (Mathf.Abs(v.Lat) > Trk.Limit - 1.2f) v.Throttle *= 0.5f;
        }

        // -------------------------------------------------------------- tabrakan antar mobil
        static readonly float[] Off = { -1.3f, 0f, 1.3f };
        void CarCollisions()
        {
            for (int i = 0; i < Cars.Count; i++)
                for (int j = i + 1; j < Cars.Count; j++)
                {
                    var a = Cars[i]; var b = Cars[j]; Vector3 d0 = b.transform.position - a.transform.position; if (d0.x * d0.x + d0.z * d0.z > 36f) continue;
                    Vector2 fa = new Vector2(Mathf.Sin(a.Yaw * Mathf.Deg2Rad), Mathf.Cos(a.Yaw * Mathf.Deg2Rad)), fb = new Vector2(Mathf.Sin(b.Yaw * Mathf.Deg2Rad), Mathf.Cos(b.Yaw * Mathf.Deg2Rad));
                    Vector2 pa = new Vector2(a.transform.position.x, a.transform.position.z), pb = new Vector2(b.transform.position.x, b.transform.position.z);
                    float best = 1e9f; Vector2 bn = Vector2.zero;
                    for (int x = 0; x < 3; x++) for (int y = 0; y < 3; y++)
                    { Vector2 ca = pa + fa * Off[x], cb = pb + fb * Off[y]; Vector2 d = cb - ca; float dist = d.magnitude; if (dist < best && dist > 0.001f) { best = dist; bn = d / dist; } }
                    const float R = 1.9f;
                    if (best < R)
                    {
                        float pen = R - best; Vector3 push = new Vector3(bn.x, 0, bn.y) * pen * 0.5f; a.transform.position -= push; b.transform.position += push;
                        float rel = Vector2.Dot(a.Vel - b.Vel, bn);
                        if (rel > 0) { a.Vel -= bn * rel * 0.55f; b.Vel += bn * rel * 0.55f; if (rel > 5f && (a.IsPlayer || b.IsPlayer)) { Sfx("S_Crash", Mathf.Clamp01(rel / 20f)); } }
                    }
                }
        }

        // -------------------------------------------------------------- update
        void Update()
        {
            float dt = Mathf.Min(Time.deltaTime, 0.05f);
            if (State == GState.Menu) { UpdateMenuCam(dt); return; }
            if (State == GState.Paused) return;
            if (State == GState.Countdown)
            {
                CountT -= dt; int shown = Mathf.CeilToInt(CountT); if (shown != CountShown) { CountShown = shown; if (shown >= 1 && shown <= 3) Sfx("S_Beep"); }
                foreach (var c in Cars) { c.Throttle = 0; c.Brake = 1f; c.Step(dt, false); if (c.IsPlayer) c.Rpm = Mathf.Lerp(c.Rpm, c.St.Redline * 0.6f * (GameUI.Touch.Gas || Inp.Key(0) ? 1f : 0.2f), 6f * dt); }
                UpdateCamera(dt);
                if (CountT <= 0f) { State = GState.Racing; Sfx("S_Go"); }
                return;
            }
            // Racing / Finished
            if (State == GState.Racing) { RaceTime += dt; ReadPlayerInput(); }
            foreach (var c in Cars)
            {
                if (c.IsAI) { if (c.Finished) { c.Throttle = 0; c.Brake = 0.5f; c.Steer *= 0.9f; } else AiDrive(c); }
                else if (State == GState.Finished) { c.Throttle = 0; c.Brake = 0.4f; c.Handbrake = false; c.NitroOn = false; }
            }
            RubberBand();
            foreach (var c in Cars) c.Step(dt, true);
            CarCollisions();
            RankAndFinish();
            if (Player.HitWall) { Sfx("S_Crash", 0.7f); Player.HitWall = false; Haptic(); }
            if (Player.Drifting && Time.frameCount % 20 == 0 && State == GState.Racing) Sfx("S_Skid", 0.25f);
            if (Player.Nitroing && Time.frameCount % 45 == 0) Sfx("S_Nitro", 0.35f);
            // arah salah
            if (State == GState.Racing)
            {
                Vector3 tn; float s, lat, h; int hint = Player.Hint; Trk.Query(Player.transform.position, ref hint, out s, out lat, out h, out tn);
                Vector3 f = Player.transform.forward; bool wrong = Player.Speed > 5f && Vector3.Dot(new Vector3(f.x, 0, f.z).normalized, tn) < -0.3f; wrongT = Mathf.Max(0, wrongT + (wrong ? dt : -dt * 2)); WrongWay = wrongT > 1f;
            }
            if (Spec.Mode == RaceMode.TimeAttack && State == GState.Racing)
            {
                TimeLeft -= dt; BonusFlash = Mathf.Max(0, BonusFlash - dt);
                while (Player.CheckpointsHit < 8 && Player.Progress >= (Player.CheckpointsHit + 1) * CpInterval) { Player.CheckpointsHit++; TimeLeft += Spec.Par * 0.09f; BonusFlash = 1.5f; Sfx("S_Coin"); }
                if (TimeLeft <= 0f) { TimeLeft = 0; FinishRace(true); }
            }
            Lap = Trk.Closed ? Mathf.Clamp(Mathf.FloorToInt(Mathf.Max(0, Player.Progress) / Trk.Total) + 1, 1, Spec.Laps) : 1;
            if (State == GState.Finished) { FinishWait -= dt; if (FinishWait <= 0 && GameUI.I.Current != UIScreen.Result) GameUI.I.Go(UIScreen.Result); }
            UpdateCamera(dt);
        }

        void Haptic()
        {
#if UNITY_ANDROID && !UNITY_EDITOR
            if (Save.D.Vibrate) Handheld.Vibrate();
#endif
        }

        void RubberBand()
        {
            if (Player == null) return;
            foreach (var c in Cars)
            {
                if (!c.IsAI) continue; float gap = c.Progress - Player.Progress; // + = bot di depan
                float target = 1f; if (gap > 40f) target = Mathf.Lerp(1f, 0.82f, Mathf.Clamp01((gap - 40f) / 160f)); else if (gap < -30f) target = Mathf.Lerp(1f, 1.07f, Mathf.Clamp01((-gap - 30f) / 120f));
                c.AiMul = Mathf.Lerp(c.AiMul, target, 0.02f);
            }
        }

        void RankAndFinish()
        {
            foreach (var c in Cars) if (!c.Finished && c.Progress >= FinishDist && Spec.Mode != RaceMode.TimeAttack || (!c.Finished && c.Progress >= FinishDist && c.IsPlayer))
            { c.Finished = true; c.FinishTime = RaceTime; }
            var sorted = new List<Vehicle>(Cars);
            sorted.Sort((a, b) => { if (a.Finished && b.Finished) return a.FinishTime.CompareTo(b.FinishTime); if (a.Finished) return -1; if (b.Finished) return 1; return b.Progress.CompareTo(a.Progress); });
            for (int i = 0; i < sorted.Count; i++) sorted[i].Place = i + 1; PlayerPlace = Player.Place;
            if (State == GState.Racing && Player.Finished) FinishRace(false);
        }

        void FinishRace(bool timeout)
        {
            if (State != GState.Racing) return;
            var r = new RaceResult(); r.TimeOut = timeout; r.Time = RaceTime; r.Place = Player.Place;
            bool ta = Spec.Mode == RaceMode.TimeAttack; r.Won = !timeout && (ta || r.Place <= 3);
            float pm = r.Place == 1 ? 1f : (r.Place == 2 ? 0.7f : (r.Place == 3 ? 0.5f : 0.12f)); if (ta) pm = timeout ? 0.12f : 1f;
            r.Coins = Mathf.RoundToInt(Spec.RewardCoins * pm);
            if (r.Won) { r.Stars = Catalog.Stars(Spec, RaceTime); bool oldBest = Save.D.Best[Spec.Global] > 0; r.NewBest = !oldBest || RaceTime < Save.D.Best[Spec.Global]; r.FirstClear = Save.Record(Spec, r.Stars, RaceTime); if (r.FirstClear) r.Diamonds = Spec.RewardDiamonds + (r.Stars == 3 ? 1 : 0); else if (r.Stars == 3 && Save.D.Stars[Spec.Global] == 3 && r.NewBest) r.Diamonds = 0; }
            Save.D.Coins += r.Coins; Save.D.Diamonds += r.Diamonds;
            var su = Save.Current; su.OilLife = Mathf.Max(0f, su.OilLife - 8f * Catalog.Oils[Mathf.Clamp(su.OilTier, 0, 3)].Wear); Save.Flush();
            Result = r; State = GState.Finished; FinishWait = timeout ? 0.8f : 2.4f; Sfx(r.Won ? "S_Buy" : "S_Crash");
            foreach (var c in Cars) if (!c.Finished && c.IsPlayer) c.Finished = true;
        }

        // -------------------------------------------------------------- kamera
        void SnapCamera() { Vector3 f = new Vector3(Mathf.Sin(camYaw * Mathf.Deg2Rad), 0, Mathf.Cos(camYaw * Mathf.Deg2Rad)); Cam.transform.position = Player.transform.position - f * 7f + Vector3.up * 2.6f; Cam.transform.LookAt(Player.transform.position + Vector3.up * 1f + f * 4f); }
        void UpdateCamera(float dt)
        {
            if (Player == null) return;
            Vector2 v = Player.Vel; float targetYaw = Player.Yaw; if (v.magnitude > 8f) { float vy = Mathf.Atan2(v.x, v.y) * Mathf.Rad2Deg; targetYaw = Player.Yaw + Mathf.Clamp(Mathf.DeltaAngle(Player.Yaw, vy), -25f, 25f) * 0.4f; }
            camYaw = Mathf.LerpAngle(camYaw, targetYaw, 1f - Mathf.Exp(-5.5f * dt));
            float sp = Mathf.Abs(Player.Speed); float dist = 6.2f + sp * 0.022f, height = 2.3f + sp * 0.006f;
            Vector3 f = new Vector3(Mathf.Sin(camYaw * Mathf.Deg2Rad), 0, Mathf.Cos(camYaw * Mathf.Deg2Rad)); Vector3 pp = Player.transform.position;
            Vector3 want = pp - f * dist + Vector3.up * height; if (State == GState.Finished) { want = pp + f * 3f + Quaternion.Euler(0, 90, 0) * f * 5f + Vector3.up * 2f; }
            Cam.transform.position = Vector3.Lerp(Cam.transform.position, want, 1f - Mathf.Exp(-9f * dt));
            Quaternion look = Quaternion.LookRotation((pp + Vector3.up * 1.0f + f * 5f) - Cam.transform.position, Vector3.up); Cam.transform.rotation = Quaternion.Slerp(Cam.transform.rotation, look, 1f - Mathf.Exp(-12f * dt));
            float tf = 66f + Mathf.Clamp(sp * 0.22f, 0f, 22f) + (Player.Nitroing ? 10f : 0f); camFov = Mathf.Lerp(camFov, tf, 1f - Mathf.Exp(-4f * dt)); Cam.fieldOfView = camFov;
        }
        void UpdateMenuCam(float dt)
        {
            if (showRoot == null) return; menuOrbit += dt * (GarageView ? 22f : 10f);
            Vector3 c = showRoot.transform.position; float ang = menuOrbit * Mathf.Deg2Rad; float r = GarageView ? 6.8f : 8.5f;
            Vector3 p = c + new Vector3(Mathf.Sin(ang) * r, GarageView ? 1.7f : 2.4f, Mathf.Cos(ang) * r);
            Cam.transform.position = Vector3.Lerp(Cam.transform.position, p, 1f - Mathf.Exp(-3f * dt)); Cam.transform.LookAt(c + Vector3.up * 0.8f); Cam.fieldOfView = 45f;
            if (Showroom != null) Showroom.transform.localPosition = Vector3.zero;
        }
    }
}

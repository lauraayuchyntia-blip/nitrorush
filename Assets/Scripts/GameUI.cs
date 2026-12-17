using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.Events;
using UnityEngine.UI;

namespace NitroRush
{
    public enum UIScreen { Main, Levels, Garage, Settings, Hud, Pause, Result }
    public class TouchState { public bool Left, Right, Gas, Brake, Drift, Nitro; public void Clear() { Left = Right = Gas = Brake = Drift = Nitro = false; } }

    /// UI uGUI murni kode (tanpa prefab / aset biner). Layout referensi 1920x1080.
    public class GameUI : MonoBehaviour
    {
        public static GameUI I; public static readonly TouchState Touch = new TouchState();
        public UIScreen Current = UIScreen.Main; Canvas canvas; Font font; readonly Dictionary<UIScreen, GameObject> screens = new Dictionary<UIScreen, GameObject>();
        GameObject topBar; Text coinTxt, diaTxt, toastTxt; float toastT;
        // palet
        static readonly Color Panel = new Color(.06f, .08f, .13f, .88f), Accent = new Color(1f, .55f, .1f), Cyan = new Color(.1f, .8f, 1f), Good = new Color(.2f, .8f, .35f), Bad = new Color(.85f, .2f, .2f), Gray = new Color(.22f, .25f, .32f), White = Color.white;

        void Awake()
        {
            I = this; font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            var cg = new GameObject("Canvas"); cg.transform.SetParent(transform, false); canvas = cg.AddComponent<Canvas>(); canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var sc = cg.AddComponent<CanvasScaler>(); sc.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize; sc.referenceResolution = new Vector2(1920, 1080); sc.matchWidthOrHeight = 0.5f; cg.AddComponent<GraphicRaycaster>();
            var es = new GameObject("EventSystem"); es.transform.SetParent(transform, false); es.AddComponent<EventSystem>();
#if ENABLE_INPUT_SYSTEM
            var mod = es.AddComponent<UnityEngine.InputSystem.UI.InputSystemUIInputModule>(); mod.AssignDefaultActions();
#else
            es.AddComponent<StandaloneInputModule>();
#endif
            BuildTopBar(); BuildMain(); BuildSettings(); BuildHud(); BuildPause(); screens[UIScreen.Levels] = NewScreen("Levels"); screens[UIScreen.Garage] = NewScreen("Garage"); screens[UIScreen.Result] = NewScreen("Result");
            topBar.transform.SetAsLastSibling();
            var tg = Box(canvas.transform, "Toast", 0.5f, 0.82f, 0, 0, 900, 90); var tb = Img(tg, new Color(0, 0, 0, 0.75f)); toastTxt = Txt(tg, "", 38, TextAnchor.MiddleCenter, White); tg.gameObject.SetActive(false);
        }

        // ============================================================ helper
        RectTransform Box(Transform p, string n, float ax, float ay, float px, float py, float w, float h)
        { var g = new GameObject(n, typeof(RectTransform)); var r = g.GetComponent<RectTransform>(); r.SetParent(p, false); r.anchorMin = r.anchorMax = new Vector2(ax, ay); r.pivot = new Vector2(ax, ay); r.anchoredPosition = new Vector2(px, py); r.sizeDelta = new Vector2(w, h); return r; }
        RectTransform Fill(Transform p, string n, float l = 0, float b = 0, float rr = 0, float t = 0)
        { var g = new GameObject(n, typeof(RectTransform)); var r = g.GetComponent<RectTransform>(); r.SetParent(p, false); r.anchorMin = Vector2.zero; r.anchorMax = Vector2.one; r.offsetMin = new Vector2(l, b); r.offsetMax = new Vector2(-rr, -t); return r; }
        Image Img(RectTransform r, Color c) { var i = r.gameObject.AddComponent<Image>(); i.color = c; return i; }
        Text Txt(RectTransform r, string s, int size, TextAnchor a, Color c)
        {
            var g = new GameObject("T", typeof(RectTransform)); var tr = g.GetComponent<RectTransform>(); tr.SetParent(r, false); tr.anchorMin = Vector2.zero; tr.anchorMax = Vector2.one; tr.offsetMin = new Vector2(8, 4); tr.offsetMax = new Vector2(-8, -4);
            var t = g.AddComponent<Text>(); t.font = font; t.text = s; t.fontSize = size; t.alignment = a; t.color = c; t.raycastTarget = false; t.horizontalOverflow = HorizontalWrapMode.Wrap; t.verticalOverflow = VerticalWrapMode.Overflow; t.resizeTextForBestFit = false; return t;
        }
        Button Btn(Transform p, string label, float ax, float ay, float px, float py, float w, float h, Color col, UnityAction on, int fs = 38)
        {
            var r = Box(p, "Btn_" + label, ax, ay, px, py, w, h); var im = Img(r, col); var b = r.gameObject.AddComponent<Button>(); b.targetGraphic = im;
            var cb = b.colors; cb.highlightedColor = new Color(1.15f, 1.15f, 1.15f); cb.pressedColor = new Color(.7f, .7f, .7f); cb.disabledColor = new Color(.5f, .5f, .5f, .6f); b.colors = cb;
            Txt(r, label, fs, TextAnchor.MiddleCenter, White); if (on != null) b.onClick.AddListener(() => { Game.I.Sfx("S_UI_Click", 0.6f); on(); }); return b;
        }
        GameObject NewScreen(string n) { var r = Fill(canvas.transform, n); var g = r.gameObject; g.SetActive(false); return g; }
        void Hold(RectTransform r, Action<bool> set)
        {
            var et = r.gameObject.AddComponent<EventTrigger>();
            Action<EventTriggerType, bool> add = (t, v) => { var e = new EventTrigger.Entry { eventID = t }; e.callback.AddListener(_ => set(v)); et.triggers.Add(e); };
            add(EventTriggerType.PointerDown, true); add(EventTriggerType.PointerUp, false); add(EventTriggerType.PointerExit, false);
        }
        public void Toast(string s) { toastTxt.text = s; toastTxt.transform.parent.gameObject.SetActive(true); toastT = 2.2f; }
        void Clear(Transform t) { for (int i = t.childCount - 1; i >= 0; i--) Destroy(t.GetChild(i).gameObject); }
        static string Num(int n) { return n.ToString("N0").Replace(',', '.'); }

        // ============================================================ navigasi
        public void Go(UIScreen s)
        {
            Current = s; Touch.Clear(); foreach (var kv in screens) kv.Value.SetActive(kv.Key == s);
            bool menu = s == UIScreen.Main || s == UIScreen.Levels || s == UIScreen.Garage || s == UIScreen.Settings; topBar.SetActive(menu); Game.I.GarageView = s == UIScreen.Garage;
            if (s == UIScreen.Levels) BuildLevels(); if (s == UIScreen.Garage) BuildGarage(); if (s == UIScreen.Result) BuildResult(); if (s == UIScreen.Main) RefreshMain();
            if (s == UIScreen.Settings) RefreshSettings();
            if (menu) RefreshTop(); if (s == UIScreen.Hud) hudMapBuilt = false;
        }
        void RefreshTop() { coinTxt.text = "KOIN  " + Num(Save.D.Coins); diaTxt.text = "DIAMOND  " + Num(Save.D.Diamonds); }

        void BuildTopBar()
        {
            var r = Box(canvas.transform, "TopBar", 1f, 1f, -24, -20, 640, 76); Img(r, Panel); topBar = r.gameObject;
            var a = Box(r, "c", 0, 0.5f, 0, 0, 320, 76); a.anchorMin = new Vector2(0, 0); a.anchorMax = new Vector2(0, 1); a.pivot = new Vector2(0, 0.5f); coinTxt = Txt(a, "", 30, TextAnchor.MiddleCenter, new Color(1f, .85f, .2f));
            var b = Box(r, "d", 1, 0.5f, 0, 0, 320, 76); b.anchorMin = new Vector2(1, 0); b.anchorMax = new Vector2(1, 1); b.pivot = new Vector2(1, 0.5f); diaTxt = Txt(b, "", 30, TextAnchor.MiddleCenter, Cyan);
        }

        void Update()
        {
            if (toastT > 0) { toastT -= Time.unscaledDeltaTime; if (toastT <= 0) toastTxt.transform.parent.gameObject.SetActive(false); }
            if (Current == UIScreen.Hud) UpdateHud();
        }

        // ============================================================ MAIN
        Text mainInfo; Button dailyBtn;
        void BuildMain()
        {
            var g = NewScreen("Main"); screens[UIScreen.Main] = g; var t = g.transform;
            var title = Box(t, "Title", 0, 1, 70, -60, 1000, 150); Txt(title, "NITRO RUSH", 120, TextAnchor.MiddleLeft, Accent);
            var sub = Box(t, "Sub", 0, 1, 76, -200, 1000, 50); Txt(sub, "300 LEVEL  -  6 AREA  -  OFFLINE & GRATIS", 30, TextAnchor.MiddleLeft, Cyan);
            Btn(t, "BALAP", 0, 0.5f, 80, 120, 560, 120, Accent, () => Go(UIScreen.Levels), 56);
            Btn(t, "GARASI & TOKO", 0, 0.5f, 80, -20, 560, 110, Gray, () => Go(UIScreen.Garage), 44);
            Btn(t, "PENGATURAN", 0, 0.5f, 80, -150, 560, 100, Gray, () => Go(UIScreen.Settings), 40);
            dailyBtn = Btn(t, "HADIAH HARIAN", 0, 0.5f, 80, -270, 560, 100, Good, () =>
            {
                if (!Save.DailyReady()) { Toast("Hadiah harian sudah diambil, kembali besok"); return; }
                int c, d; Save.ClaimDaily(out c, out d); Game.I.Sfx("S_Buy"); Toast("Hadiah: " + Num(c) + " koin" + (d > 0 ? " + " + d + " diamond" : "") + "  (hari ke-" + Save.D.Streak + ")"); RefreshTop(); RefreshMain();
            }, 40);
            var info = Box(t, "Info", 1, 0, -40, 40, 760, 220); Img(info, new Color(0, 0, 0, 0.35f)); mainInfo = Txt(info, "", 32, TextAnchor.MiddleLeft, White);
        }
        void RefreshMain()
        {
            var c = Catalog.FindCar(Save.D.Selected); var st = Catalog.Compute(Save.Current); int done = 0; foreach (int s in Save.D.Stars) if (s > 0) done++;
            mainInfo.text = "Mobil: " + c.Name + "   (PI " + Mathf.RoundToInt(st.Rating) + ")\nMesin: " + Catalog.FindEngine(Save.Current.EngineId).Name + "\nLevel selesai: " + done + " / 300";
            dailyBtn.GetComponentInChildren<Text>().text = Save.DailyReady() ? "HADIAH HARIAN (SIAP!)" : "HADIAH HARIAN";
        }

        // ============================================================ LEVELS
        int selArea = 0, selLevel = 0;
        void BuildLevels()
        {
            var g = screens[UIScreen.Levels]; Clear(g.transform); var t = g.transform; Img(Fill(t, "bg"), new Color(.03f, .04f, .08f, 0.96f));
            Btn(t, "< KEMBALI", 0, 1, 30, -24, 300, 80, Gray, () => Go(UIScreen.Main), 34);
            // tab area
            for (int a = 0; a < Catalog.NumAreas; a++)
            {
                int aa = a; bool open = Save.AreaUnlocked(a); string nm = (a + 1) + (open ? "" : " [X]"); var col = a == selArea ? Accent : (open ? Gray : new Color(.12f, .12f, .15f));
                Btn(t, nm, 0, 1, 350 + a * 130, -24, 120, 80, col, () => { selArea = aa; selLevel = 0; BuildLevels(); }, 34);
            }
            var A = Catalog.Areas[selArea]; bool unlocked = Save.AreaUnlocked(selArea);
            var head = Box(t, "Head", 0, 1, 40, -130, 1100, 70); Txt(head, A.Name + (A.Enclosed ? "  (TERTUTUP)" : "  (TERBUKA)") + "   " + Save.AreaDone(selArea) + "/50", 40, TextAnchor.MiddleLeft, A.Accent);
            var desc = Box(t, "Desc", 0, 1, 40, -200, 1150, 80); Txt(desc, unlocked ? A.Desc : "TERKUNCI - selesaikan 50 level area " + selArea + " dulu (" + Save.AreaDone(selArea - 1) + "/50).", 30, TextAnchor.UpperLeft, unlocked ? new Color(.8f, .85f, .9f) : new Color(1f, .5f, .4f));
            for (int l = 0; l < 50; l++)
            {
                int ll = l; int row = l / 10, col = l % 10; bool ok = Save.LevelUnlocked(selArea, l); int stars = Save.D.Stars[selArea * 50 + l]; var spec = Catalog.MakeLevel(selArea, l);
                Color c = !ok ? new Color(.12f, .12f, .15f) : (spec.Boss ? new Color(.7f, .15f, .15f) : (stars > 0 ? new Color(.12f, .42f, .25f) : Gray)); if (ok && l == selLevel) c = Accent;
                var b = Btn(t, (l + 1) + "\n" + (ok ? (stars > 0 ? new string('*', stars) : "-") : "X"), 0, 1, 40 + col * 112, -290 - row * 130, 104, 120, c, () => { if (ok) { selLevel = ll; BuildLevels(); } else Toast("Level terkunci"); }, 30);
            }
            // detail
            var d = Box(t, "Detail", 1, 1, -30, -130, 640, 800); Img(d, Panel); var sp2 = Catalog.MakeLevel(selArea, selLevel); int g2 = selArea * 50 + selLevel;
            string[] md = { "Balap: kejar posisi 1-3 untuk lulus.", "Sprint: titik ke titik, 1 putaran.", "Time Attack: lewati checkpoint untuk menambah waktu." };
            string info = sp2.Title + "\n\n" + md[(int)sp2.Mode] + "\n\nPanjang: " + Mathf.RoundToInt(sp2.LengthM) + " m x " + sp2.Laps + (sp2.Mode == RaceMode.Sprint ? "" : " putaran") + "\nLawan: " + sp2.NumAI + " bot  (maks ~" + Mathf.RoundToInt(sp2.AiTop) + " km/j)\n3 bintang: di bawah " + sp2.Par.ToString("0") + " detik\nHadiah: " + Num(sp2.RewardCoins) + " koin" + (sp2.RewardDiamonds > 0 ? " + " + sp2.RewardDiamonds + " diamond" : "") + "\nRekor: " + (Save.D.Best[g2] > 0 ? Save.D.Best[g2].ToString("0.0") + " dt" : "-");
            var it = Box(d, "I", 0, 1, 10, -10, 620, 620); Txt(it, info, 32, TextAnchor.UpperLeft, White);
            bool can = Save.LevelUnlocked(selArea, selLevel); var st = Btn(d, can ? "MULAI" : "TERKUNCI", 0.5f, 0, 0, 26, 560, 120, can ? Good : Gray, () => { if (can) Game.I.StartRace(selArea, selLevel); }, 56); st.interactable = can;
        }

        // ============================================================ GARASI & TOKO
        string tab = "STAT"; RectTransform garContent;
        void BuildGarage()
        {
            var g = screens[UIScreen.Garage]; Clear(g.transform); var t = g.transform;
            Btn(t, "< KEMBALI", 0, 1, 30, -24, 300, 80, Gray, () => { Save.Flush(); Go(UIScreen.Main); }, 34);
            var c = Catalog.FindCar(Save.D.Selected); var title = Box(t, "Car", 0, 0, 40, 40, 900, 120); Txt(title, c.Name + "   (kelas " + c.Class + ")\n" + Catalog.FindEngine(Save.Current.EngineId).Name, 40, TextAnchor.LowerLeft, White);
            var panel = Box(t, "Panel", 1, 0, -20, 20, 860, 940); Img(panel, Panel);
            string[] tabs = { "STAT", "PART", "MESIN", "OLI", "CAT", "MOBIL", "TUKAR" };
            for (int i = 0; i < tabs.Length; i++) { string tn = tabs[i]; Btn(panel, tn, 0, 1, 10 + i * 120, -10, 116, 70, tn == tab ? Accent : Gray, () => { tab = tn; BuildGarage(); }, 24); }
            // scroll
            var sv = Box(panel, "SV", 0, 0, 10, 10, 840, 840); sv.anchorMin = new Vector2(0, 0); sv.anchorMax = new Vector2(1, 1); sv.offsetMin = new Vector2(10, 10); sv.offsetMax = new Vector2(-10, -90);
            var vp = Fill(sv, "VP"); vp.gameObject.AddComponent<RectMask2D>(); Img(vp, new Color(0, 0, 0, 0.001f));
            var ct = new GameObject("Content", typeof(RectTransform)).GetComponent<RectTransform>(); ct.SetParent(vp, false); ct.anchorMin = new Vector2(0, 1); ct.anchorMax = new Vector2(1, 1); ct.pivot = new Vector2(0.5f, 1); ct.offsetMin = new Vector2(0, 0); ct.offsetMax = new Vector2(0, 0);
            var vl = ct.gameObject.AddComponent<VerticalLayoutGroup>(); vl.spacing = 8; vl.childControlHeight = true; vl.childControlWidth = true; vl.childForceExpandHeight = false; vl.childForceExpandWidth = true;
            ct.gameObject.AddComponent<ContentSizeFitter>().verticalFit = ContentSizeFitter.FitMode.PreferredSize;
            var sr = sv.gameObject.AddComponent<ScrollRect>(); sr.content = ct; sr.viewport = vp; sr.horizontal = false; sr.vertical = true; sr.movementType = ScrollRect.MovementType.Clamped; sr.scrollSensitivity = 40; garContent = ct;
            switch (tab) { case "STAT": TabStat(); break; case "PART": TabPart(); break; case "MESIN": TabEngine(); break; case "OLI": TabOil(); break; case "CAT": TabPaint(); break; case "MOBIL": TabCar(); break; default: TabExchange(); break; }
            RefreshTop();
        }
        void Row(string title, string sub, string btn, bool enabled, UnityAction on, Color? sw = null, Color? btnCol = null)
        {
            var r = new GameObject("Row", typeof(RectTransform)).GetComponent<RectTransform>(); r.SetParent(garContent, false); r.gameObject.AddComponent<LayoutElement>().preferredHeight = 118; Img(r, new Color(1, 1, 1, 0.06f));
            float x = 12; if (sw.HasValue) { var s = Box(r, "sw", 0, 0.5f, 12, 0, 44, 44); Img(s, sw.Value); x = 66; }
            var tt = Box(r, "t", 0, 0.5f, x, 0, 520 - (x - 12), 110); tt.anchorMin = new Vector2(0, 0); tt.anchorMax = new Vector2(0, 1); tt.pivot = new Vector2(0, 0.5f); tt.offsetMin = new Vector2(x, 4); tt.offsetMax = new Vector2(520, -4);
            var ti = Txt(tt, title + (string.IsNullOrEmpty(sub) ? "" : "\n<size=24><color=#9fb0c8>" + sub + "</color></size>"), 30, TextAnchor.MiddleLeft, White); ti.supportRichText = true;
            if (!string.IsNullOrEmpty(btn)) { var b = Btn(r, btn, 1, 0.5f, -10, 0, 270, 92, btnCol ?? (enabled ? Good : Gray), on, 28); b.interactable = enabled; }
        }
        void After(bool ok, string okMsg, string failMsg) { if (ok) { Game.I.Sfx("S_Buy"); Toast(okMsg); Game.I.RefreshShowroom(); } else Toast(failMsg); BuildGarage(); }
        static string Price(int coins, int dia) { return dia > 0 ? dia + " DIAMOND" : (coins > 0 ? Num(coins) + " KOIN" : "GRATIS"); }

        void Stat(string n, float v, float max, string txt)
        {
            var r = new GameObject("Stat", typeof(RectTransform)).GetComponent<RectTransform>(); r.SetParent(garContent, false); r.gameObject.AddComponent<LayoutElement>().preferredHeight = 70;
            var l = Box(r, "l", 0, 0.5f, 10, 0, 220, 60); Txt(l, n, 30, TextAnchor.MiddleLeft, White);
            var bg = Box(r, "bg", 0, 0.5f, 240, 0, 360, 26); Img(bg, new Color(1, 1, 1, 0.12f)); var f = Box(bg, "f", 0, 0.5f, 0, 0, 360f * Mathf.Clamp01(v / max), 26); Img(f, Accent);
            var tv = Box(r, "v", 1, 0.5f, -10, 0, 200, 60); Txt(tv, txt, 30, TextAnchor.MiddleRight, White);
        }
        void TabStat()
        {
            var s = Catalog.Compute(Save.Current); Stat("PI", s.Rating, 100, Mathf.RoundToInt(s.Rating).ToString()); Stat("Kec. Maks", s.Top, 460, Mathf.RoundToInt(s.Top) + " km/j"); Stat("Akselerasi", s.Accel, 25, s.Accel.ToString("0.0"));
            Stat("Grip", s.Grip, 2f, s.Grip.ToString("0.00")); Stat("Handling", s.Handling, 2f, s.Handling.ToString("0.00")); Stat("Rem", s.Brake, 40, s.Brake.ToString("0.0")); Stat("Nitro", s.Nitro, 12, s.Nitro.ToString("0.0") + " dt");
            Stat("Tenaga", s.HP, 900, Mathf.RoundToInt(s.HP) + " HP"); Stat("Torsi", s.Tq, 1200, Mathf.RoundToInt(s.Tq) + " Nm"); Stat("Berat", s.Mass, 2000, Mathf.RoundToInt(s.Mass) + " kg"); Stat("Redline", s.Redline, 17000, Mathf.RoundToInt(s.Redline) + " rpm");
            Stat("Umur oli", Save.Current.OilLife, 100, Mathf.RoundToInt(Save.Current.OilLife) + "%");
        }
        void TabPart()
        {
            var su = Save.Current;
            for (int i = 0; i < Catalog.NumSlots; i++)
            {
                int slot = i; var si = Catalog.Slots[i]; int tier = su.Tier(i); string cur = Catalog.PartName(i, tier); bool max = tier >= 4;
                if (max) Row(si.Name, cur + "  [MAKS]", "MAKS", false, null);
                else { int nt = tier + 1; int cc = Catalog.PartCoins(i, nt), dd = Catalog.PartDiamonds(i, nt); string nn = Catalog.PartName(i, nt); bool afford = Save.D.Coins >= cc && Save.D.Diamonds >= dd; Row(si.Name, cur + "  >  " + nn, Price(cc, dd), true, () => After(Save.BuyPart(Save.Current, slot), "Terpasang: " + Catalog.PartName(slot, Save.Current.Tier(slot)), "Uang tidak cukup"), null, afford ? Good : Bad); }
            }
        }
        void TabEngine()
        {
            var su = Save.Current;
            foreach (var e0 in Catalog.Engines)
            {
                var e = e0; bool owned = Save.D.Engines.Contains(e.Id); bool on = su.EngineId == e.Id; string sub = e.HP + " HP / " + e.Torque + " Nm / " + e.Weight + " kg / " + e.Redline + " rpm";
                if (on) Row(e.Name, sub, "TERPASANG", false, null);
                else if (owned) Row(e.Name, sub, "PASANG", true, () => { Save.Current.EngineId = e.Id; Save.Flush(); After(true, "Mesin dipasang: " + e.Name, ""); });
                else Row(e.Name, sub, "BELI " + Price(e.Coins, e.Diamonds), true, () => After(Save.BuyEngine(e), "Mesin dibeli. Tekan PASANG.", "Uang tidak cukup"), null, (Save.D.Coins >= e.Coins && Save.D.Diamonds >= e.Diamonds) ? Good : Bad);
            }
        }
        void TabOil()
        {
            var su = Save.Current; var oil = Catalog.Oils[su.OilTier];
            Row(oil.Name, "Umur " + Mathf.RoundToInt(su.OilLife) + "%  |  tenaga x" + oil.PowerMul.ToString("0.00") + "  |  redline +" + oil.RevBonus, null, false, null);
            Row("Servis / ganti oli", su.OilLife > 99f ? "Oli masih baru" : "Kembalikan umur oli ke 100%", Price(oil.ServiceCoins, 0), su.OilLife <= 99f, () => After(Save.ServiceOil(Save.Current), "Oli diganti", "Koin kurang"));
            if (su.OilTier < Catalog.Oils.Length - 1) { var nx = Catalog.Oils[su.OilTier + 1]; Row("Upgrade: " + nx.Name, "tenaga x" + nx.PowerMul.ToString("0.00") + ", aus " + Mathf.RoundToInt(nx.Wear * 100) + "%, redline +" + nx.RevBonus, Price(nx.UpgradeCoins, 0), true, () => After(Save.UpgradeOil(Save.Current), "Oli di-upgrade", "Koin kurang")); }
            else Row("Oli sudah maksimal", "Racing Ester", "MAKS", false, null);
            Row("Info", "Oli aus tiap balapan. Di bawah 30% tenaga turun sampai 15%.", null, false, null);
        }
        void TabPaint()
        {
            for (int i = 0; i < Catalog.Paints.Length; i++)
            {
                int pi = i; bool owned = Save.D.Paints.Contains(i); bool on = Save.Current.Paint == i; Color col = i == 0 ? Catalog.FindCar(Save.D.Selected).Col : Catalog.Paints[i];
                if (on) Row(Catalog.PaintNames[i], "Dipakai", "DIPAKAI", false, null, col);
                else if (owned) Row(Catalog.PaintNames[i], "", "PAKAI", true, () => { Save.Current.Paint = pi; Save.Flush(); After(true, "Cat diganti", ""); }, col);
                else Row(Catalog.PaintNames[i], "", "BELI 250 KOIN", true, () => { bool ok = Save.BuyPaint(pi); if (ok) { Save.Current.Paint = pi; Save.Flush(); } After(ok, "Cat dibeli", "Koin kurang"); }, col);
            }
        }
        void TabCar()
        {
            foreach (var c0 in Catalog.Cars)
            {
                var c = c0; bool owned = Save.D.Cars.Contains(c.Id); bool sel = Save.D.Selected == c.Id; var st = Catalog.Compute(Catalog.StockSetup(c.Id));
                string sub = "Kelas " + c.Class + " | " + Mathf.RoundToInt(st.Top) + " km/j | " + Mathf.RoundToInt(st.HP) + " HP | " + c.Body;
                if (sel) Row(c.Name, sub, "DIPILIH", false, null, c.Col);
                else if (owned) Row(c.Name, sub, "PILIH", true, () => { Save.D.Selected = c.Id; Save.Flush(); After(true, "Mobil dipilih: " + c.Name, ""); }, c.Col);
                else Row(c.Name, sub, "BELI " + Price(c.Coins, c.Diamonds), true, () => After(Save.BuyCar(c), "Mobil baru: " + c.Name, "Uang tidak cukup"), c.Col, (Save.D.Coins >= c.Coins && Save.D.Diamonds >= c.Diamonds) ? Good : Bad);
            }
        }
        void TabExchange()
        {
            Row("Tukar diamond ke koin", "1 diamond = 1.000 koin", null, false, null);
            foreach (int n in new[] { 1, 5, 20 }) { int nn = n; Row(nn + " diamond", "jadi " + Num(nn * 1000) + " koin", "TUKAR", Save.D.Diamonds >= nn, () => After(Save.Exchange(nn), "+" + Num(nn * 1000) + " koin", "Diamond kurang")); }
            Row("Cara dapat diamond", "Bintang 3 pertama kali, level BOSS, dan hadiah harian. Tanpa pembelian uang asli.", null, false, null);
        }

        // ============================================================ PENGATURAN
        readonly List<Action> settingRefresh = new List<Action>();
        void BuildSettings()
        {
            var g = NewScreen("Settings"); screens[UIScreen.Settings] = g; var t = g.transform; Img(Fill(t, "bg"), new Color(.03f, .04f, .08f, 0.96f));
            Btn(t, "< KEMBALI", 0, 1, 30, -24, 300, 80, Gray, () => { Save.Flush(); Go(UIScreen.Main); }, 34);
            var h = Box(t, "H", 0, 1, 380, -24, 800, 80); Txt(h, "PENGATURAN", 56, TextAnchor.MiddleLeft, Accent);
            float y = -140;
            Slider(t, "Musik", y, () => Save.D.Music, v => { Save.D.Music = v; Game.I.ApplySettings(); }); y -= 90;
            Slider(t, "Efek suara", y, () => Save.D.Sfx, v => { Save.D.Sfx = v; }); y -= 100;
            Choice(t, "Kualitas", y, new[] { "RENDAH", "SEDANG", "TINGGI" }, () => Save.D.Quality, v => { Save.D.Quality = v; }); y -= 100;
            Choice(t, "FPS", y, new[] { "30", "60" }, () => Save.D.Fps == 60 ? 1 : 0, v => { Save.D.Fps = v == 1 ? 60 : 30; Game.I.ApplySettings(); }); y -= 100;
            Choice(t, "Resolusi", y, new[] { "60%", "80%", "100%" }, () => Save.D.ResScale, v => { Save.D.ResScale = v; Game.I.ApplySettings(); }); y -= 100;
            Choice(t, "Kemudi", y, new[] { "TOMBOL", "MIRING HP" }, () => Save.D.Tilt ? 1 : 0, v => Save.D.Tilt = v == 1); y -= 100;
            Choice(t, "Nitro otomatis", y, new[] { "MATI", "HIDUP" }, () => Save.D.AutoNitro ? 1 : 0, v => Save.D.AutoNitro = v == 1); y -= 100;
            Choice(t, "Efek kecepatan / shader", y, new[] { "MATI", "HIDUP" }, () => Save.D.SpeedFx ? 1 : 0, v => Save.D.SpeedFx = v == 1); y -= 100;
            Choice(t, "Pohon & dekorasi", y, new[] { "MATI", "HIDUP" }, () => Save.D.Scenery ? 1 : 0, v => Save.D.Scenery = v == 1); y -= 100;
            Choice(t, "Getar", y, new[] { "MATI", "HIDUP" }, () => Save.D.Vibrate ? 1 : 0, v => Save.D.Vibrate = v == 1);
            int confirm = 0; Button rb = null; rb = Btn(t, "RESET PROGRES", 1, 0, -40, 40, 460, 90, Bad, () => { confirm++; if (confirm == 1) { rb.GetComponentInChildren<Text>().text = "TEKAN LAGI = HAPUS SEMUA"; } else { Save.Reset(); Game.I.ApplySettings(); Game.I.RefreshShowroom(); Toast("Progres direset"); confirm = 0; rb.GetComponentInChildren<Text>().text = "RESET PROGRES"; RefreshSettings(); } }, 30);
        }
        void RefreshSettings() { foreach (var a in settingRefresh) a(); }
        void Slider(Transform p, string label, float y, Func<float> get, Action<float> set)
        {
            var l = Box(p, label, 0, 1, 60, y, 520, 70); Txt(l, label, 38, TextAnchor.MiddleLeft, White);
            var r = Box(p, "Slider", 0, 1, 620, y - 10, 700, 50); var sl = r.gameObject.AddComponent<UnityEngine.UI.Slider>();
            var bg = Fill(r, "bg", 0, 15, 0, 15); Img(bg, new Color(1, 1, 1, 0.15f));
            var fa = Fill(r, "FA", 0, 15, 0, 15); var fi = Fill(fa, "Fill"); Img(fi, Accent); fi.anchorMax = new Vector2(0, 1); fi.sizeDelta = new Vector2(0, 0); sl.fillRect = fi;
            var ha = Fill(r, "HA", 10, 0, 10, 0); var hd = Box(ha, "H", 0, 0.5f, 0, 0, 40, 60); Img(hd, White); sl.handleRect = hd; sl.targetGraphic = hd.GetComponent<Image>(); sl.minValue = 0; sl.maxValue = 1;
            sl.onValueChanged.AddListener(v => set(v)); settingRefresh.Add(() => sl.SetValueWithoutNotify(get()));
        }
        void Choice(Transform p, string label, float y, string[] opts, Func<int> get, Action<int> set)
        {
            var l = Box(p, label, 0, 1, 60, y, 520, 70); Txt(l, label, 38, TextAnchor.MiddleLeft, White); var btns = new List<Button>();
            for (int i = 0; i < opts.Length; i++)
            { int ii = i; var b = Btn(p, opts[i], 0, 1, 620 + i * 250, y, 240, 70, Gray, () => { set(ii); RefreshSettings(); }, 28); btns.Add(b); }
            settingRefresh.Add(() => { int cur = get(); for (int i = 0; i < btns.Count; i++) btns[i].GetComponent<Image>().color = i == cur ? Accent : Gray; });
        }

        // ============================================================ HUD
        Text spdTxt, gearTxt, lapTxt, posTxt, timeTxt, countTxt, warnTxt, bonusTxt; RectTransform rpmFill, nitroFill; RawImage fxImg, mapImg; Image[] mapDots; GameObject leftBtns; bool hudMapBuilt; Texture2D mapTex, fxTex;
        void BuildHud()
        {
            var g = NewScreen("Hud"); screens[UIScreen.Hud] = g; var t = g.transform;
            // overlay efek kecepatan (shader/tekstur prosedural)
            var fx = Fill(t, "Fx"); fxImg = fx.gameObject.AddComponent<RawImage>(); fxImg.raycastTarget = false; fxTex = MakeSpeedTex(); fxImg.texture = fxTex; fxImg.color = new Color(1, 1, 1, 0);
            // minimap
            var mm = Box(t, "Map", 0, 1, 24, -24, 270, 270); Img(mm, new Color(0, 0, 0, 0.45f)); var mi = Box(mm, "Img", 0.5f, 0.5f, 0, 0, 260, 260); mapImg = mi.gameObject.AddComponent<RawImage>(); mapImg.raycastTarget = false; mapDots = new Image[8];
            for (int i = 0; i < 8; i++) { var d = Box(mi, "d" + i, 0.5f, 0.5f, 0, 0, i == 0 ? 16 : 11, i == 0 ? 16 : 11); mapDots[i] = Img(d, i == 0 ? new Color(1f, .9f, .1f) : new Color(1f, .3f, .3f)); mapDots[i].raycastTarget = false; }
            // info kiri-atas bawah map
            var lp = Box(t, "Lap", 0, 1, 24, -306, 270, 50); lapTxt = Txt(lp, "", 34, TextAnchor.MiddleLeft, White); var po = Box(t, "Pos", 0, 1, 24, -350, 270, 90); posTxt = Txt(po, "", 70, TextAnchor.MiddleLeft, Accent);
            var tm = Box(t, "Time", 0.5f, 1, 0, -24, 400, 70); timeTxt = Txt(tm, "", 50, TextAnchor.MiddleCenter, White); var bo = Box(t, "Bonus", 0.5f, 1, 0, -96, 400, 50); bonusTxt = Txt(bo, "", 36, TextAnchor.MiddleCenter, Good);
            var wr = Box(t, "Warn", 0.5f, 0.75f, 0, 0, 800, 90); warnTxt = Txt(wr, "", 60, TextAnchor.MiddleCenter, Bad);
            var ct = Box(t, "Count", 0.5f, 0.5f, 0, 0, 600, 300); countTxt = Txt(ct, "", 220, TextAnchor.MiddleCenter, White);
            // speedometer
            var sp = Box(t, "Spd", 1, 1, -30, -24, 360, 110); spdTxt = Txt(sp, "0", 100, TextAnchor.MiddleRight, White); var su = Box(t, "Unit", 1, 1, -30, -118, 360, 40); Txt(su, "km/j", 30, TextAnchor.MiddleRight, Cyan);
            var gr = Box(t, "Gear", 1, 1, -30, -160, 360, 60); gearTxt = Txt(gr, "", 44, TextAnchor.MiddleRight, Accent);
            var rb = Box(t, "RpmBg", 1, 1, -30, -226, 360, 18); Img(rb, new Color(1, 1, 1, 0.15f)); rpmFill = Box(rb, "F", 0, 0.5f, 0, 0, 0, 18); Img(rpmFill, Accent);
            var nb = Box(t, "NitroBg", 1, 1, -30, -254, 360, 18); Img(nb, new Color(1, 1, 1, 0.15f)); nitroFill = Box(nb, "F", 0, 0.5f, 0, 0, 0, 18); Img(nitroFill, Cyan);
            Btn(t, "II", 1, 1, -30, -290, 100, 80, new Color(0, 0, 0, 0.5f), () => Game.I.Pause(true), 44);
            // tombol sentuh
            leftBtns = new GameObject("Steer", typeof(RectTransform)); leftBtns.transform.SetParent(t, false); var lr = leftBtns.GetComponent<RectTransform>(); lr.anchorMin = Vector2.zero; lr.anchorMax = Vector2.one; lr.offsetMin = Vector2.zero; lr.offsetMax = Vector2.zero;
            TouchBtn(leftBtns.transform, "<", 0, 0, 40, 40, 230, 230, v => Touch.Left = v); TouchBtn(leftBtns.transform, ">", 0, 0, 300, 40, 230, 230, v => Touch.Right = v);
            TouchBtn(t, "GAS", 1, 0, -40, 40, 300, 260, v => Touch.Gas = v, new Color(.15f, .6f, .25f, 0.7f)); TouchBtn(t, "REM", 1, 0, -360, 40, 220, 170, v => Touch.Brake = v, new Color(.7f, .2f, .2f, 0.7f));
            TouchBtn(t, "NITRO", 1, 0, -360, 230, 220, 150, v => Touch.Nitro = v, new Color(.1f, .5f, .9f, 0.75f)); TouchBtn(t, "DRIFT", 1, 0, -600, 40, 200, 140, v => Touch.Drift = v, new Color(.6f, .4f, .1f, 0.7f));
        }
        void TouchBtn(Transform p, string label, float ax, float ay, float px, float py, float w, float h, Action<bool> set, Color? c = null)
        { var r = Box(p, "TB_" + label, ax, ay, px, py, w, h); Img(r, c ?? new Color(1, 1, 1, 0.22f)); Txt(r, label, label.Length > 2 ? 44 : 90, TextAnchor.MiddleCenter, new Color(1, 1, 1, 0.9f)); Hold(r, set); }

        Texture2D MakeSpeedTex()
        {
            int n = 128; var tx = new Texture2D(n, n, TextureFormat.RGBA32, false); tx.wrapMode = TextureWrapMode.Clamp; var cols = new Color32[n * n];
            for (int y = 0; y < n; y++) for (int x = 0; x < n; x++)
                { float dx = (x - n * 0.5f) / (n * 0.5f), dy = (y - n * 0.5f) / (n * 0.5f); float r = Mathf.Sqrt(dx * dx + dy * dy); float a = Mathf.Atan2(dy, dx); int b = Mathf.FloorToInt((a + Mathf.PI) / (2 * Mathf.PI) * 90f); float hsh = Mathf.Abs(Mathf.Sin(b * 12.9898f) * 43758.5453f % 1f);
                  float line = hsh > 0.62f ? 1f : 0f; float edge = Mathf.SmoothStep(0.45f, 1.05f, r); cols[y * n + x] = new Color32(255, 255, 255, (byte)(Mathf.Clamp01(line * edge) * 255)); }
            tx.SetPixels32(cols); tx.Apply(); return tx;
        }
        void BuildMapTex()
        {
            var tr = Game.I.Trk; if (tr == null) return; int n = 256; if (mapTex == null) { mapTex = new Texture2D(n, n, TextureFormat.RGBA32, false); mapTex.filterMode = FilterMode.Bilinear; }
            var px = new Color32[n * n]; Vector2 size = tr.BoundsMax - tr.BoundsMin; float sc = (n - 24f) / Mathf.Max(size.x, size.y); mapScale = sc; mapOrigin = (tr.BoundsMin + tr.BoundsMax) * 0.5f;
            for (int i = 0; i < tr.N; i++)
            {
                Vector2 a = (tr.P[i] - mapOrigin) * sc + Vector2.one * (n * 0.5f), b = (tr.P[(i + 1) % tr.N] - mapOrigin) * sc + Vector2.one * (n * 0.5f); if (!tr.Closed && i == tr.N - 1) break;
                int steps = Mathf.CeilToInt(Vector2.Distance(a, b)) + 1;
                for (int s = 0; s <= steps; s++) { Vector2 p = Vector2.Lerp(a, b, s / (float)steps); for (int ox = -1; ox <= 1; ox++) for (int oy = -1; oy <= 1; oy++) { int x = Mathf.RoundToInt(p.x) + ox, y = Mathf.RoundToInt(p.y) + oy; if (x >= 0 && y >= 0 && x < n && y < n) px[y * n + x] = new Color32(230, 230, 240, 255); } }
            }
            mapTex.SetPixels32(px); mapTex.Apply(); mapImg.texture = mapTex; hudMapBuilt = true;
        }
        float mapScale; Vector2 mapOrigin;
        void UpdateHud()
        {
            var G = Game.I; if (G.Player == null || G.Trk == null) return; if (!hudMapBuilt) BuildMapTex(); var p = G.Player;
            leftBtns.SetActive(!Save.D.Tilt);
            float kmh = Mathf.Abs(p.Speed) * 3.6f; spdTxt.text = Mathf.RoundToInt(kmh).ToString(); gearTxt.text = "G" + p.Gear;
            rpmFill.sizeDelta = new Vector2(360f * Mathf.Clamp01(Mathf.InverseLerp(p.St.Idle, p.St.Redline, p.Rpm)), 18); nitroFill.sizeDelta = new Vector2(360f * Mathf.Clamp01(p.NitroLeft / Mathf.Max(0.1f, p.St.Nitro)), 18);
            lapTxt.text = G.Trk.Closed ? "LAP " + G.Lap + "/" + G.Spec.Laps : "SPRINT " + Mathf.Clamp(Mathf.RoundToInt(100f * Mathf.Max(0f, p.Progress) / G.FinishDist), 0, 100) + "%"; posTxt.text = p.Place + "/" + G.Cars.Count;
            timeTxt.text = G.Spec.Mode == RaceMode.TimeAttack ? "SISA " + Mathf.Max(0f, G.TimeLeft).ToString("0.0") : G.RaceTime.ToString("0.0"); bonusTxt.text = G.BonusFlash > 0 ? "+ WAKTU!" : "";
            warnTxt.text = G.WrongWay ? "ARAH SALAH!" : (p.Place > 3 && G.State == GState.Racing && G.Spec.Mode != RaceMode.TimeAttack && Time.frameCount % 90 < 45 ? "" : "");
            countTxt.text = G.State == GState.Countdown ? (G.CountShown >= 1 && G.CountShown <= 3 ? G.CountShown.ToString() : "") : (G.State == GState.Racing && G.RaceTime < 0.8f ? "GO!" : (G.State == GState.Finished ? (G.Result != null && G.Result.TimeOut ? "WAKTU HABIS" : "FINISH!") : ""));
            float fxA = Save.D.SpeedFx ? Mathf.Clamp01((kmh - 120f) / 220f) * 0.35f + (p.Nitroing ? 0.4f : 0f) : 0f; fxImg.color = new Color(p.Nitroing ? 0.6f : 1f, p.Nitroing ? 0.85f : 1f, 1f, fxA);
            // minimap dots
            for (int i = 0; i < mapDots.Length; i++)
            {
                if (i >= G.Cars.Count) { mapDots[i].gameObject.SetActive(false); continue; }
                var v = G.Cars[i]; mapDots[i].gameObject.SetActive(true); Vector2 pp = (new Vector2(v.transform.position.x, v.transform.position.z) - mapOrigin) * mapScale; mapDots[i].rectTransform.anchoredPosition = pp * (260f / 256f);
            }
        }

        // ============================================================ PAUSE & RESULT
        void BuildPause()
        {
            var g = NewScreen("Pause"); screens[UIScreen.Pause] = g; var t = g.transform; Img(Fill(t, "dim"), new Color(0, 0, 0, 0.6f));
            var h = Box(t, "H", 0.5f, 0.5f, 0, 250, 700, 120); Txt(h, "PAUSE", 100, TextAnchor.MiddleCenter, Accent);
            Btn(t, "LANJUT", 0.5f, 0.5f, 0, 90, 520, 110, Good, () => Game.I.Pause(false), 50); Btn(t, "ULANGI", 0.5f, 0.5f, 0, -50, 520, 100, Gray, () => Game.I.Restart(), 44); Btn(t, "KE MENU", 0.5f, 0.5f, 0, -180, 520, 100, Bad, () => Game.I.EnterMenu(), 44);
        }
        void BuildResult()
        {
            var g = screens[UIScreen.Result]; Clear(g.transform); var t = g.transform; var G = Game.I; var r = G.Result; if (r == null) return; Img(Fill(t, "dim"), new Color(0, 0, 0, 0.72f));
            var p = Box(t, "P", 0.5f, 0.5f, 0, 0, 900, 820); Img(p, Panel);
            var h = Box(p, "H", 0.5f, 1, 0, -20, 860, 120); Txt(h, r.Won ? "LEVEL SELESAI!" : (r.TimeOut ? "WAKTU HABIS" : "BELUM LULUS"), 80, TextAnchor.MiddleCenter, r.Won ? Good : Bad);
            var st = Box(p, "S", 0.5f, 1, 0, -150, 860, 110); Txt(st, r.Won ? new string('*', r.Stars) + new string('-', 3 - r.Stars) : "Finis posisi 1-3 untuk lulus", 80, TextAnchor.MiddleCenter, new Color(1f, .85f, .2f));
            string info = "Posisi: " + r.Place + " / " + G.Cars.Count + "\nWaktu: " + r.Time.ToString("0.00") + " dt" + (r.NewBest && r.Won ? "   (REKOR BARU!)" : "") + "\n\n+ " + Num(r.Coins) + " koin" + (r.Diamonds > 0 ? "\n+ " + r.Diamonds + " diamond" + (r.FirstClear ? " (bonus pertama kali)" : "") : "") + "\n\nUmur oli: " + Mathf.RoundToInt(Save.Current.OilLife) + "%" + (Save.Current.OilLife < 30 ? "  (SERVIS OLI!)" : "");
            var it = Box(p, "I", 0.5f, 1, 0, -270, 820, 360); Txt(it, info, 40, TextAnchor.UpperCenter, White);
            bool next = r.Won && G.Spec.Level < 49 || (r.Won && G.Spec.Level == 49 && G.Spec.Area < 5);
            if (next) Btn(p, "LEVEL BERIKUTNYA", 0.5f, 0, 0, 190, 640, 100, Good, () => { int a = G.Spec.Area, l = G.Spec.Level + 1; if (l >= 50) { a++; l = 0; } if (Save.LevelUnlocked(a, l)) G.StartRace(a, l); else { selArea = Mathf.Min(a, 5); G.EnterMenu(); Go(UIScreen.Levels); } }, 40);
            Btn(p, "ULANGI", 0.5f, 0, -220, 60, 340, 100, Gray, () => G.Restart(), 40); Btn(p, "MENU", 0.5f, 0, 220, 60, 340, 100, Gray, () => { selArea = G.Spec.Area; selLevel = G.Spec.Level; G.EnterMenu(); Go(UIScreen.Levels); }, 40);
        }
    }
}

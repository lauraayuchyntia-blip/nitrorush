using System;
using UnityEngine;

namespace NitroRush
{
    public enum Slot { Mirror, FrontBumper, RearBumper, Spoiler, SideSkirt, Hood, Wheels, Tires, Exhaust, Headlights, Brakes, Suspension, Transmission, Turbo, Intake, NitroTank, Lightweight }
    public enum Body { Hatch, Sedan, Coupe, Muscle, Super, Suv }
    public enum RaceMode { Circuit, Sprint, TimeAttack }

    public struct StatMod { public float Top, Accel, Grip, Handling, Brake, Mass, Nitro;
        public StatMod(float t, float a, float g, float h, float b, float m, float n) { Top = t; Accel = a; Grip = g; Handling = h; Brake = b; Mass = m; Nitro = n; } }

    public class SlotInfo { public Slot S; public string Name; public string[] Tiers; public StatMod PerTier; public int BasePrice, DiamondT4; public bool Visual; }
    public class CarDef { public string Id, Name; public Body Body; public int Coins, Diamonds; public float Mass, Top, Grip, Handling, Brake; public string Engine; public Color Col; public int Class; }
    public class EngineDef { public string Id, Name; public int Coins, Diamonds; public float HP, Torque, Weight, Redline, Idle; public int Sound; }
    public class OilDef { public string Name; public int UpgradeCoins, ServiceCoins; public float PowerMul, Wear, RevBonus; }
    public class AreaDef { public string Name, Desc; public bool Enclosed; public Color Sky, Accent; public float RewardMul; }

    [Serializable] public class CarSetup
    {
        public string CarId = "kancil"; public string EngineId = "i4_13"; public int OilTier = 0; public float OilLife = 100f;
        public int[] Tiers = new int[Catalog.NumSlots]; public int Paint = 0;
        public int Tier(int i) { return (Tiers != null && i >= 0 && i < Tiers.Length) ? Tiers[i] : 0; }
    }

    public struct CarStats { public float Top, Accel, Grip, Handling, Brake, Mass, Nitro, Redline, Idle, HP, Tq, Rating, Height; public int Sound; }

    public class LevelSpec
    {
        public int Area, Level, Global, Seed, Laps, NumAI, RewardCoins, RewardDiamonds; public RaceMode Mode;
        public float LengthM, Curv, Hill, Width, AiTop, AiSkill, Par; public bool Boss; public string Title;
    }

    public static class Catalog
    {
        public const int NumAreas = 6, LevelsPerArea = 50, TotalLevels = 300, NumSlots = 17;
        static Color C(float r, float g, float b) { return new Color(r, g, b, 1f); }
        static CarDef Car(string id, string n, Body b, int c, int d, float m, float t, float g, float h, float br, string e, Color col, int k)
        { return new CarDef { Id = id, Name = n, Body = b, Coins = c, Diamonds = d, Mass = m, Top = t, Grip = g, Handling = h, Brake = br, Engine = e, Col = col, Class = k }; }
        static EngineDef Eng(string id, string n, int c, int d, float hp, float tq, float w, float red, float idle, int snd)
        { return new EngineDef { Id = id, Name = n, Coins = c, Diamonds = d, HP = hp, Torque = tq, Weight = w, Redline = red, Idle = idle, Sound = snd }; }

        public static readonly CarDef[] Cars = {
            Car("kancil","Kancil GT",Body.Hatch,0,0,900,150,1.00f,1.00f,1.00f,"i4_13",C(.90f,.15f,.12f),1),
            Car("rusa","Rusa RS",Body.Hatch,6000,0,980,165,1.04f,1.05f,1.02f,"i4_15",C(.10f,.45f,.90f),1),
            Car("banteng","Banteng Sedan",Body.Sedan,9000,0,1250,175,1.00f,0.95f,1.05f,"i4_20",C(.85f,.85f,.88f),2),
            Car("elang","Elang Coupe",Body.Coupe,18000,0,1150,200,1.10f,1.10f,1.08f,"i4_20t",C(.95f,.70f,.05f),2),
            Car("macan","Macan Muscle",Body.Muscle,32000,0,1500,215,0.95f,0.90f,1.05f,"v8_57",C(.05f,.05f,.07f),3),
            Car("harimau","Harimau SUV",Body.Suv,28000,0,1700,185,1.05f,0.88f,1.00f,"diesel_22",C(.15f,.50f,.20f),3),
            Car("badak","Badak Rally",Body.Suv,60000,0,1350,205,1.15f,1.00f,1.10f,"i4_20t",C(.95f,.45f,.05f),3),
            Car("pari","Pari Drift",Body.Coupe,45000,0,1200,225,0.92f,1.20f,1.05f,"rotary_13",C(.70f,.15f,.85f),3),
            Car("garuda","Garuda S",Body.Coupe,55000,0,1300,245,1.12f,1.10f,1.12f,"v6_30",C(.95f,.95f,.10f),4),
            Car("komodo","Komodo GT",Body.Muscle,80000,0,1550,265,1.05f,0.95f,1.12f,"v8_57",C(.20f,.60f,.25f),4),
            Car("naga","Naga Turbo",Body.Super,150000,0,1350,300,1.20f,1.15f,1.20f,"v6_35tt",C(.85f,.10f,.10f),5),
            Car("cendrawasih","Cendrawasih E",Body.Coupe,0,90,1500,280,1.15f,1.10f,1.15f,"ev_dual",C(.10f,.85f,.90f),4),
            Car("rajawali","Rajawali R",Body.Super,0,120,1250,330,1.25f,1.20f,1.25f,"v8_40",C(.95f,.95f,.98f),5),
            Car("phoenix","Phoenix X1",Body.Super,0,250,1300,360,1.30f,1.25f,1.30f,"ev_hyper",C(1f,.30f,0f),5),
            Car("singa","Singa Hyper",Body.Super,0,400,1250,390,1.35f,1.30f,1.35f,"v8_40",C(.98f,.80f,.15f),5),
        };
        public static readonly EngineDef[] Engines = {
            Eng("i4_13","1.3L I4 Standar",0,0,75,110,95,6800,900,0),
            Eng("i4_15","1.5L I4 VVT",4000,0,110,145,105,7200,900,0),
            Eng("i4_20","2.0L I4 DOHC",9000,0,160,200,120,7400,850,0),
            Eng("i4_20t","2.0L I4 Turbo",22000,0,280,380,135,7000,850,0),
            Eng("diesel_22","2.2L Diesel Turbo",16000,0,190,450,190,5200,800,4),
            Eng("rotary_13","1.3L Rotary Twin",30000,0,260,300,95,9000,1000,3),
            Eng("v6_30","3.0L V6 NA",35000,0,300,330,170,7600,850,1),
            Eng("v6_35tt","3.5L V6 Twin Turbo",85000,0,520,620,190,7400,850,1),
            Eng("v8_57","5.7L V8 Muscle",48000,0,420,540,230,6600,750,2),
            Eng("v8_40","4.0L V8 Flat-Plane",140000,0,620,560,200,8400,800,2),
            Eng("ev_dual","Motor Listrik Dual",0,70,450,700,160,14000,500,5),
            Eng("ev_hyper","Motor Listrik Hyper 4x",0,180,800,1100,210,16000,500,5),
        };
        public static readonly OilDef[] Oils = {
            new OilDef{Name="Oli Mineral",UpgradeCoins=0,ServiceCoins=60,PowerMul=0.96f,Wear=1.00f,RevBonus=0},
            new OilDef{Name="Oli Semi Sintetik",UpgradeCoins=400,ServiceCoins=120,PowerMul=0.99f,Wear=0.70f,RevBonus=150},
            new OilDef{Name="Oli Full Sintetik",UpgradeCoins=1600,ServiceCoins=220,PowerMul=1.02f,Wear=0.50f,RevBonus=300},
            new OilDef{Name="Oli Racing Ester",UpgradeCoins=6000,ServiceCoins=400,PowerMul=1.05f,Wear=0.35f,RevBonus=500},
        };
        public static readonly Color[] Paints = {
            C(-1,-1,-1), C(.90f,.10f,.10f), C(.10f,.40f,.95f), C(.95f,.75f,.05f), C(.10f,.75f,.30f), C(.95f,.95f,.95f), C(.04f,.04f,.05f),
            C(.95f,.35f,.05f), C(.65f,.15f,.85f), C(.05f,.85f,.90f), C(.98f,.40f,.65f), C(.45f,.47f,.50f), C(.55f,.85f,.10f) };
        public static readonly string[] PaintNames = { "Bawaan","Merah","Biru","Kuning","Hijau","Putih","Hitam","Oranye","Ungu","Cyan","Pink","Abu","Lime" };

        public static readonly AreaDef[] Areas = {
            new AreaDef{Name="Lembah Terbuka",Desc="Area terbuka luas. Selesaikan 50 level untuk membuka area berikutnya.",Enclosed=false,Sky=C(.35f,.62f,.95f),Accent=C(1f,.6f,.1f),RewardMul=1f},
            new AreaDef{Name="Terowongan Kota",Desc="Terowongan beton sempit dengan lampu strip.",Enclosed=true,Sky=C(.02f,.03f,.06f),Accent=C(.1f,.85f,1f),RewardMul=1.3f},
            new AreaDef{Name="Garasi Bertingkat",Desc="Parkiran tertutup berlorong, tikungan rapat.",Enclosed=true,Sky=C(.04f,.04f,.04f),Accent=C(1f,.85f,.1f),RewardMul=1.6f},
            new AreaDef{Name="Stadion Indoor",Desc="Arena tertutup dengan lintasan lebar.",Enclosed=true,Sky=C(.05f,.02f,.08f),Accent=C(1f,.2f,.8f),RewardMul=2f},
            new AreaDef{Name="Tambang Bawah Tanah",Desc="Gua tambang gelap, lintasan sempit.",Enclosed=true,Sky=C(.03f,.02f,.02f),Accent=C(1f,.4f,.1f),RewardMul=2.5f},
            new AreaDef{Name="Pabrik Neon",Desc="Pabrik futuristik, kecepatan tinggi.",Enclosed=true,Sky=C(.01f,.02f,.04f),Accent=C(.3f,1f,.4f),RewardMul=3.2f},
        };

        static SlotInfo SI(Slot s, string n, string[] t, StatMod m, int bp, int d4, bool v) { return new SlotInfo { S = s, Name = n, Tiers = t, PerTier = m, BasePrice = bp, DiamondT4 = d4, Visual = v }; }
        static string[] T(params string[] a) { return a; }
        public static readonly SlotInfo[] Slots = {
            SI(Slot.Mirror,"Spion",T("Spion Sport","Spion Aero","Spion Karbon","Spion Kamera Racing"),new StatMod(0.8f,0,0,0.3f,0,0,0),200,5,true),
            SI(Slot.FrontBumper,"Bumper Depan",T("Lip Sport","Bumper Aero","Splitter Karbon","Splitter Racing"),new StatMod(0.6f,0,0.6f,0.5f,0,0,0),600,12,true),
            SI(Slot.RearBumper,"Bumper Belakang",T("Lip Belakang","Diffuser Aero","Diffuser Karbon","Diffuser Racing"),new StatMod(0.8f,0,0.6f,0.3f,0,0,0),600,12,true),
            SI(Slot.Spoiler,"Spoiler",T("Spoiler Bebek","Spoiler Sayap","Sayap GT","Sayap Tinggi Racing"),new StatMod(-0.3f,0,1f,0.8f,0,0,0),900,15,true),
            SI(Slot.SideSkirt,"Side Skirt",T("Skirt Sport","Skirt Aero","Skirt Karbon","Skirt Racing"),new StatMod(0.3f,0,0.5f,0.4f,0,0,0),500,10,true),
            SI(Slot.Hood,"Kap Mesin",T("Kap Scoop","Kap Aluminium","Kap Karbon","Kap Karbon Vent"),new StatMod(0.5f,0.4f,0,0,0,-4,0),700,12,true),
            SI(Slot.Wheels,"Velg",T("Velg Sport 17","Velg Forged 18","Velg Ringan 19","Velg Magnesium 19"),new StatMod(0,0.5f,0,0.8f,0,-2,0),1200,18,true),
            SI(Slot.Tires,"Ban",T("Ban Sport","Ban Semi-Slick","Ban Slick","Ban Slick Soft"),new StatMod(0,0,2f,0.4f,1.5f,0,0),1500,20,true),
            SI(Slot.Exhaust,"Knalpot",T("Knalpot Sport","Knalpot Stainless","Knalpot Titanium","Knalpot Race Dual"),new StatMod(1.2f,1f,0,0,0,-3,0),1000,14,true),
            SI(Slot.Headlights,"Lampu Depan",T("Lampu LED","Lampu Projector","Lampu Laser","Lampu Matrix"),new StatMod(0,0,0,0.2f,0,0,0),400,8,true),
            SI(Slot.Brakes,"Rem",T("Rem Sport","Rem Cakram Besar","Rem Keramik","Rem Karbon-Keramik"),new StatMod(0,0,0,0,4f,0,0),1100,16,true),
            SI(Slot.Suspension,"Suspensi",T("Per Sport","Coilover","Coilover Adjustable","Suspensi Aktif"),new StatMod(0,0,0.8f,1.5f,0,0,0),1400,18,true),
            SI(Slot.Transmission,"Transmisi",T("Rasio Sport","Close Ratio","Sequential","Dual-Clutch Racing"),new StatMod(2f,1.8f,0,0,0,0,0),2000,25,false),
            SI(Slot.Turbo,"Turbo / Supercharger",T("Turbo Kecil","Turbo Besar","Twin Turbo","Supercharger Racing"),new StatMod(2.5f,2.5f,0,0,0,8,0),3000,30,false),
            SI(Slot.Intake,"Filter Udara",T("Filter Terbuka","Intake Dingin","Intake Racing","Intake Karbon"),new StatMod(1f,1.2f,0,0,0,-1,0),800,10,false),
            SI(Slot.NitroTank,"Tabung Nitro",T("Nitro Kecil","Nitro Sedang","Nitro Besar","Nitro Dual"),new StatMod(0,0,0,0,0,4,0.8f),1500,20,true),
            SI(Slot.Lightweight,"Paket Ringan",T("Lepas Jok","Panel Ringan","Kaca Polikarbonat","Rangka Karbon"),new StatMod(0,0.5f,0,0,0,-18,0),2500,28,false),
        };
        static readonly float[] TierMul = { 0f, 1f, 2.2f, 3.6f, 5.5f };
        static readonly float[] PriceMul = { 0f, 1f, 2.8f, 7f, 0f };

        public static CarDef FindCar(string id) { foreach (var c in Cars) if (c.Id == id) return c; return Cars[0]; }
        public static EngineDef FindEngine(string id) { foreach (var e in Engines) if (e.Id == id) return e; return Engines[0]; }
        public static int PartCoins(int slot, int tier) { tier = Mathf.Clamp(tier, 0, 4); return Mathf.RoundToInt(Slots[slot].BasePrice * PriceMul[tier]); }
        public static int PartDiamonds(int slot, int tier) { return tier == 4 ? Slots[slot].DiamondT4 : 0; }
        public static string PartName(int slot, int tier) { return (tier >= 1 && tier <= 4) ? Slots[slot].Tiers[tier - 1] : "Standar"; }

        public static CarSetup StockSetup(string carId)
        { var s = new CarSetup(); s.CarId = carId; s.EngineId = FindCar(carId).Engine; s.Tiers = new int[NumSlots]; return s; }

        public static CarStats Compute(CarSetup s)
        {
            var car = FindCar(s.CarId); var def = FindEngine(car.Engine); var eng = FindEngine(s.EngineId);
            StatMod m = new StatMod();
            for (int i = 0; i < NumSlots; i++)
            {
                var b = Slots[i].PerTier; float k = TierMul[Mathf.Clamp(s.Tier(i), 0, 4)];
                m.Top += b.Top * k; m.Accel += b.Accel * k; m.Grip += b.Grip * k; m.Handling += b.Handling * k; m.Brake += b.Brake * k; m.Mass += b.Mass * k; m.Nitro += b.Nitro * k;
            }
            var oil = Oils[Mathf.Clamp(s.OilTier, 0, Oils.Length - 1)];
            float life = s.OilLife >= 30f ? 1f : Mathf.Lerp(0.85f, 1f, Mathf.Max(0f, s.OilLife) / 30f);
            var r = new CarStats();
            r.HP = eng.HP * oil.PowerMul * life; r.Tq = eng.Torque * oil.PowerMul * life;
            r.Mass = Mathf.Max(650f, car.Mass + eng.Weight - def.Weight + m.Mass);
            float hpkg = r.HP / r.Mass;
            r.Accel = (2.5f + hpkg * 22f) * (1f + m.Accel * 0.01f);
            float hr = Mathf.Sqrt(Mathf.Max(1f, r.HP) / Mathf.Max(1f, def.HP));
            r.Top = Mathf.Clamp(car.Top * (1f + 0.35f * (hr - 1f)) + m.Top, 80f, 460f);
            r.Grip = car.Grip * (1f + m.Grip * 0.01f);
            r.Handling = car.Handling * (1f + m.Handling * 0.01f) * Mathf.Pow(1000f / r.Mass, 0.15f);
            r.Brake = 16f * car.Brake * (1f + m.Brake * 0.01f);
            r.Nitro = 3f + m.Nitro; r.Redline = eng.Redline + oil.RevBonus; r.Idle = eng.Idle; r.Sound = eng.Sound;
            r.Height = -0.015f * s.Tier((int)Slot.Suspension);
            r.Rating = Mathf.Clamp((0.12f * r.Top + 1.4f * r.Accel + 10f * r.Grip + 8f * r.Handling + 0.25f * r.Brake - 30f) * 0.9f, 1f, 100f);
            return r;
        }

        // PRNG deterministik (mulberry32) - sama dengan port JS yang sudah divalidasi 300/300
        public class Rng
        {
            uint a; public Rng(int seed) { a = (uint)seed; }
            public float F() { a += 0x6D2B79F5u; uint t = a; t = (t ^ (t >> 15)) * (t | 1u); t ^= t + (t ^ (t >> 7)) * (t | 61u); return (t ^ (t >> 14)) / 4294967296f; }
            public float R(float lo, float hi) { return lo + (hi - lo) * F(); }
        }

        public static LevelSpec MakeLevel(int area, int level)
        {
            area = Mathf.Clamp(area, 0, NumAreas - 1); level = Mathf.Clamp(level, 0, LevelsPerArea - 1);
            var L = new LevelSpec { Area = area, Level = level, Global = area * LevelsPerArea + level };
            L.Seed = 7919 * (L.Global + 1) + 104729 * (area + 3);
            var R = new Rng(L.Seed);
            float T0 = L.Global / (float)(TotalLevels - 1);
            L.Boss = level % 10 == 9; int mm = level % 5;
            L.Mode = mm == 3 ? RaceMode.Sprint : (mm == 4 ? RaceMode.TimeAttack : RaceMode.Circuit);
            if (L.Boss) L.Mode = RaceMode.Circuit;
            L.Laps = L.Mode == RaceMode.Sprint ? 1 : (L.Mode == RaceMode.TimeAttack ? 2 : 2 + level / 20);
            if (L.Boss) L.Laps = 3 + area / 3;
            bool enc = Areas[area].Enclosed;
            float bas = L.Mode == RaceMode.Sprint ? R.R(2600f, 4800f) : R.R(900f, 1900f);
            L.LengthM = bas + area * 80f; // meter
            L.Curv = Mathf.Clamp(0.25f + 0.55f * R.F() + 0.1f * T0, 0.15f, 0.95f);
            L.Hill = enc ? R.R(0f, 0.45f) : R.R(0.15f, 0.9f);
            L.Width = Mathf.Clamp(R.R(1500f, 1900f) - T0 * 450f - (enc ? 150f : 0f), 900f, 1900f) * 0.01f;
            L.NumAI = Mathf.Clamp(3 + level / 12 + (L.Boss ? 1 : 0), 3, 6);
            L.AiTop = Mathf.Lerp(135f, 330f, Mathf.Pow(T0, 0.9f)) * (L.Boss ? 1.05f : 1f);
            L.AiSkill = Mathf.Lerp(0.55f, 1f, T0);
            L.Par = (L.LengthM * L.Laps) / (L.AiTop * 0.55f / 3.6f) + 5f;
            if (L.Mode == RaceMode.TimeAttack) L.Par *= 0.92f;
            float rb = (300f + 14f * L.Global) * Areas[area].RewardMul;
            L.RewardCoins = Mathf.RoundToInt(rb * (L.Boss ? 2.5f : 1f) * (L.Mode == RaceMode.Sprint ? 1.2f : 1f));
            L.RewardDiamonds = L.Boss ? 4 + area * 2 : 0;
            string[] mn = { "Balap", "Sprint", "Time Attack" };
            L.Title = (area + 1) + "-" + (level + 1) + "  " + mn[(int)L.Mode] + (L.Boss ? "  [BOSS]" : "");
            return L;
        }
        public static int Stars(LevelSpec s, float sec) { return sec <= s.Par ? 3 : (sec <= s.Par * 1.25f ? 2 : 1); }
    }
}

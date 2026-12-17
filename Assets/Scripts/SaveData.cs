using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;

namespace NitroRush
{
    [Serializable] public class SaveData
    {
        public int Coins = 5000, Diamonds = 20;
        public List<string> Cars = new List<string> { "kancil" };
        public List<string> Engines = new List<string> { "i4_13" };
        public List<int> Paints = new List<int> { 0 };
        public List<CarSetup> Garage = new List<CarSetup> { Catalog.StockSetup("kancil") };
        public string Selected = "kancil";
        public int[] Stars = new int[Catalog.TotalLevels];
        public float[] Best = new float[Catalog.TotalLevels];
        public float Music = 0.6f, Sfx = 0.9f; public int Quality = 1, Fps = 30, ResScale = 1; public bool Tilt = false, AutoNitro = false, SpeedFx = true, Scenery = true, Vibrate = true;
        public long LastDaily = 0; public int Streak = 0;
    }

    public static class Save
    {
        public static SaveData D; static string Path0 { get { return System.IO.Path.Combine(Application.persistentDataPath, "nitrorush.json"); } }
        public static void Load()
        {
            try { if (File.Exists(Path0)) D = JsonUtility.FromJson<SaveData>(File.ReadAllText(Path0)); } catch (Exception) { D = null; }
            if (D == null) D = new SaveData();
            if (D.Stars == null || D.Stars.Length != Catalog.TotalLevels) D.Stars = new int[Catalog.TotalLevels];
            if (D.Best == null || D.Best.Length != Catalog.TotalLevels) D.Best = new float[Catalog.TotalLevels];
            if (D.Garage == null || D.Garage.Count == 0) { D.Garage = new List<CarSetup> { Catalog.StockSetup("kancil") }; D.Selected = "kancil"; }
        }
        public static void Flush() { try { File.WriteAllText(Path0, JsonUtility.ToJson(D)); } catch (Exception) { } }
        public static void Reset() { D = new SaveData(); Flush(); }

        public static CarSetup Setup(string id)
        {
            foreach (var s in D.Garage) if (s.CarId == id) return s;
            var n = Catalog.StockSetup(id); D.Garage.Add(n); return n;
        }
        public static CarSetup Current { get { return Setup(D.Selected); } }

        public static bool Spend(int coins, int diamonds)
        { if (D.Coins < coins || D.Diamonds < diamonds) return false; D.Coins -= coins; D.Diamonds -= diamonds; Flush(); return true; }

        public static bool BuyCar(CarDef c)
        { if (D.Cars.Contains(c.Id)) return false; if (!Spend(c.Coins, c.Diamonds)) return false; D.Cars.Add(c.Id); D.Garage.Add(Catalog.StockSetup(c.Id)); D.Selected = c.Id; if (!D.Engines.Contains(c.Engine)) D.Engines.Add(c.Engine); Flush(); return true; }
        public static bool BuyPart(CarSetup s, int slot)
        {
            int next = s.Tier(slot) + 1; if (next > 4) return false;
            if (!Spend(Catalog.PartCoins(slot, next), Catalog.PartDiamonds(slot, next))) return false; s.Tiers[slot] = next; Flush(); return true;
        }
        public static bool BuyEngine(EngineDef e)
        { if (D.Engines.Contains(e.Id)) return false; if (!Spend(e.Coins, e.Diamonds)) return false; D.Engines.Add(e.Id); Flush(); return true; }
        public static bool UpgradeOil(CarSetup s)
        { if (s.OilTier >= Catalog.Oils.Length - 1) return false; var o = Catalog.Oils[s.OilTier + 1]; if (!Spend(o.UpgradeCoins, 0)) return false; s.OilTier++; s.OilLife = 100f; Flush(); return true; }
        public static bool ServiceOil(CarSetup s)
        { if (s.OilLife > 99f) return false; if (!Spend(Catalog.Oils[s.OilTier].ServiceCoins, 0)) return false; s.OilLife = 100f; Flush(); return true; }
        public static bool BuyPaint(int idx)
        { if (D.Paints.Contains(idx)) return true; if (!Spend(250, 0)) return false; D.Paints.Add(idx); Flush(); return true; }
        public static bool Exchange(int diamonds)
        { if (!Spend(0, diamonds)) return false; D.Coins += diamonds * 1000; Flush(); return true; }

        public static bool AreaUnlocked(int a)
        { if (a <= 0) return true; for (int l = 0; l < Catalog.LevelsPerArea; l++) if (D.Stars[(a - 1) * Catalog.LevelsPerArea + l] <= 0) return false; return true; }
        public static bool LevelUnlocked(int a, int l)
        { if (!AreaUnlocked(a)) return false; if (l == 0) return true; return D.Stars[a * Catalog.LevelsPerArea + l - 1] > 0; }
        public static int AreaDone(int a) { int n = 0; for (int l = 0; l < Catalog.LevelsPerArea; l++) if (D.Stars[a * Catalog.LevelsPerArea + l] > 0) n++; return n; }

        /// Hasil: apakah baru pertama kali selesai (untuk bonus diamond).
        public static bool Record(LevelSpec sp, int stars, float time)
        {
            int g = sp.Global; bool first = D.Stars[g] <= 0 && stars > 0;
            if (stars > D.Stars[g]) D.Stars[g] = stars;
            if (stars > 0 && (D.Best[g] <= 0 || time < D.Best[g])) D.Best[g] = time;
            Flush(); return first;
        }

        // Hadiah harian: kembalikan (koin, diamond) bila bisa diklaim, selain itu null
        public static bool DailyReady() { return DateTime.UtcNow.Date.Ticks / TimeSpan.TicksPerDay != D.LastDaily; }
        public static void ClaimDaily(out int coins, out int diamonds)
        {
            long today = DateTime.UtcNow.Date.Ticks / TimeSpan.TicksPerDay;
            D.Streak = (D.LastDaily == today - 1) ? Mathf.Min(D.Streak + 1, 7) : 1; D.LastDaily = today;
            coins = 500 * D.Streak; diamonds = (D.Streak == 7) ? 10 : (D.Streak % 3 == 0 ? 2 : 0);
            D.Coins += coins; D.Diamonds += diamonds; Flush();
        }
    }
}

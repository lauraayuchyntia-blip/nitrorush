#if UNITY_EDITOR
using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.SceneManagement;
using UnityEngine.Rendering;

namespace NitroRush.EditorTools
{
    /// Dipanggil CI: -executeMethod NitroRush.EditorTools.NitroBuild.Android
    public static class NitroBuild
    {
        const string ScenePath = "Assets/Scenes/Main.unity";

        [MenuItem("NitroRush/Konfigurasi project")]
        public static void Configure()
        {
            PlayerSettings.companyName = "NitroRush";
            PlayerSettings.productName = "Nitro Rush";
            var t = NamedBuildTarget.Android;
            PlayerSettings.SetApplicationIdentifier(t, "com.nitrorush.racing");
            PlayerSettings.SetScriptingBackend(t, ScriptingImplementation.IL2CPP);
            PlayerSettings.SetManagedStrippingLevel(t, ManagedStrippingLevel.Low);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel25;
            PlayerSettings.Android.targetSdkVersion = AndroidSdkVersions.AndroidApiLevelAuto;
            // OpenGL ES 3.0+ dulu (aman untuk PowerVR GE8320), Vulkan sebagai cadangan
            PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android, false);
            PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new[] { GraphicsDeviceType.OpenGLES3, GraphicsDeviceType.Vulkan });
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.AutoRotation;
            PlayerSettings.allowedAutorotateToLandscapeLeft = true; PlayerSettings.allowedAutorotateToLandscapeRight = true;
            PlayerSettings.allowedAutorotateToPortrait = false; PlayerSettings.allowedAutorotateToPortraitUpsideDown = false;
            PlayerSettings.gpuSkinning = false; PlayerSettings.stripEngineCode = true;
            PlayerSettings.colorSpace = ColorSpace.Gamma; // lebih ringan di GPU low-end
            PlayerSettings.SetPropertyBool("useCustomKeystore", false, t);
            EditorUserBuildSettings.buildAppBundle = false;
            EditorUserBuildSettings.androidBuildSubtarget = MobileTextureSubtarget.ASTC;
            EditorUserBuildSettings.development = false;
            if (PlayerSettings.Android.bundleVersionCode < 1) PlayerSettings.Android.bundleVersionCode = 1;
            PlayerSettings.bundleVersion = Environment.GetEnvironmentVariable("VERSION") ?? "1.0.0";
        }

        static void EnsureScene()
        {
            if (!File.Exists(ScenePath))
            {
                Directory.CreateDirectory("Assets/Scenes");
                var sc = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
                EditorSceneManager.SaveScene(sc, ScenePath);
            }
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
            AssetDatabase.SaveAssets(); AssetDatabase.Refresh();
        }

        static string Arg(string name, string def)
        {
            var a = Environment.GetCommandLineArgs();
            for (int i = 0; i < a.Length - 1; i++) if (a[i] == name) return a[i + 1];
            return def;
        }

        public static void Android()
        {
            try
            {
                Configure(); EnsureScene();
                string dir = Arg("-customBuildPath", "build/Android"); if (dir.EndsWith(".apk")) dir = Path.GetDirectoryName(dir);
                Directory.CreateDirectory(dir);
                var opt = new BuildPlayerOptions { scenes = new[] { ScenePath }, locationPathName = Path.Combine(dir, "NitroRush.apk"), target = BuildTarget.Android, targetGroup = BuildTargetGroup.Android, options = BuildOptions.None };
                var rep = BuildPipeline.BuildPlayer(opt);
                Console.WriteLine("Build result: " + rep.summary.result + "  size=" + rep.summary.totalSize + "  errors=" + rep.summary.totalErrors);
                EditorApplication.Exit(rep.summary.result == UnityEditor.Build.Reporting.BuildResult.Succeeded ? 0 : 1);
            }
            catch (Exception e) { Console.WriteLine("BUILD EXCEPTION: " + e); EditorApplication.Exit(2); }
        }
    }
}
#endif

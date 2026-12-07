using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

namespace MiniMundos.Launcher
{
    static class Session71
    {
        [StructLayout(LayoutKind.Sequential)]
        struct Rect { public int Left, Top, Right, Bottom; }
        [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr window, out Rect rect);
        [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr window, int field);

        // Compilado apenas no perfil temporário de Testar-Sessoes71.ps1.
        static int Main(string[] args)
        {
            try
            {
                string local = Environment.GetEnvironmentVariable("LOCALAPPDATA");
                if (!Path.GetFullPath(local).StartsWith(Path.GetTempPath(), StringComparison.OrdinalIgnoreCase) ||
                    !File.Exists(Path.Combine(local, "fixture-71"))) return 2;
                var store = new Store(Path.Combine(local, "MiniMundos", "TestLauncher"));
                using (store.Lock())
                {
                    var catalog = store.GetCatalog();
                    string mode = args[1];
                    store.Write("godot.txt", args[0]);
                    bool companion = mode == "companion";
                    bool interactive = companion || mode == "normal";
                    bool closed = false, dimensions = false, top = false;
                    var watch = Stopwatch.StartNew();
                    var monitor = new Thread(() => {
                        while (watch.Elapsed.TotalSeconds < 120)
                        {
                            Thread.Sleep(250);
                            try
                            {
                                var marker = (store.Read("engine.txt") ?? "").Split(':');
                                if (marker.Length != 2) continue;
                                using (var process = Process.GetProcessById(int.Parse(marker[0])))
                                {
                                    if (process.StartTime.ToUniversalTime().Ticks != long.Parse(marker[1]) ||
                                        !String.Equals(process.MainModule.FileName, args[0], StringComparison.OrdinalIgnoreCase)) continue;
                                    var window = process.MainWindowHandle;
                                    Rect rect;
                                    if (window == IntPtr.Zero || !GetClientRect(window, out rect)) continue;
                                    Thread.Sleep(1800);
                                    if (!GetClientRect(window, out rect)) continue;
                                    dimensions = rect.Right == 480 && rect.Bottom == 270;
                                    top = (GetWindowLong(window, -20) & 8) != 0;
                                    closed = process.CloseMainWindow();
                                    if (closed) return;
                                }
                            }
                            catch (ArgumentException) { }
                            catch (InvalidOperationException) { }
                            catch (System.ComponentModel.Win32Exception) { }
                            catch (IOException) { }
                        }
                    });
                    monitor.IsBackground = true;
                    if (interactive) monitor.Start();
                    var version = mode == "59" ? GodotAdapter.Previous : mode == "70" || !File.Exists(Path.Combine(local, "fixture-81")) ? GodotAdapter.Ring : catalog.Candidate;
                    string sha = store.Play(GameProfile.All[0], version, mode == "rollback", Console.WriteLine,
                        companion ? RunMode.Companion : interactive ? RunMode.Normal : RunMode.WindowSmoke);
                    if (interactive && (!monitor.Join(3000) || !closed || (companion && (!dimensions || !top)))) return 3;
                    if (mode == "rollback" && sha != GodotAdapter.Previous.Sha) return 4;
                    Console.WriteLine("PASS " + mode + " " + sha + (companion ? " 480x270 topmost" : ""));
                }
                return 0;
            }
            catch (Exception error) { Console.Error.WriteLine(error.Message); return 1; }
        }
    }
}

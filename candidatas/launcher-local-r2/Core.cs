using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace MiniMundos.Launcher
{
    sealed class Version
    {
        public readonly string Label, Ref, Sha;
        public override string ToString() { return Label; }
        public Version(string label, string reference, string sha) { Label = label; Ref = reference; Sha = sha; }
    }

    sealed class Catalog
    {
        public readonly int Revision;
        public readonly Version Approved, Candidate, Sandbox;
        public Catalog(int revision, Version approved, Version candidate, Version sandbox = null)
        {
            Revision = revision;
            Approved = approved;
            Candidate = candidate;
            Sandbox = sandbox;
        }

        public static bool ValidSha(string sha) { return Regex.IsMatch(sha ?? "", @"\A[a-f0-9]{40}\z"); }

        static IDictionary<string, object> Fields(object value, params string[] keys)
        {
            var fields = value as IDictionary<string, object>;
            if (fields == null || fields.Count != keys.Length || keys.Any(key => !fields.ContainsKey(key)))
                throw new LauncherError("Esquema do manifesto inválido.");
            return fields;
        }

        static Version ReadVersion(object value, string refPattern, string project = null)
        {
            var fields = project == null ? Fields(value, "label", "ref", "sha") : Fields(value, "label", "ref", "sha", "project");
            if (project != null && !Equals(fields["project"], project))
                throw new LauncherError("Subpasta do projeto não autorizada.");
            string label = fields["label"] as string;
            string reference = fields["ref"] as string;
            string sha = fields["sha"] as string;
            if (!Regex.IsMatch(label ?? "", @"\A[^\p{C}]{1,70}\z") ||
                !Regex.IsMatch(reference ?? "", refPattern) || !ValidSha(sha))
                throw new LauncherError("Rótulo, referência ou SHA inválido no manifesto.");
            return new Version(label, reference, sha);
        }

        public static Catalog Parse(string json)
        {
            var serializer = new JavaScriptSerializer { MaxJsonLength = 16384, RecursionLimit = 8 };
            IDictionary<string, object> fields;
            try
            {
                var value = serializer.DeserializeObject(json) as IDictionary<string, object>;
                bool modern = value != null && value.ContainsKey("schema") && Equals(value["schema"], 2);
                fields = modern ? Fields(value, "schema", "revision", "game", "approved", "candidate", "sandbox")
                    : Fields(value, "schema", "revision", "game", "approved", "candidate");
                if ((!modern && !Equals(fields["schema"], 1)) || !(fields["revision"] is int) ||
                    (int)fields["revision"] < 1 || !Equals(fields["game"], "minimundos"))
                    throw new LauncherError("Versão do esquema ou jogo inválido no manifesto.");
                return new Catalog((int)fields["revision"], ReadVersion(fields["approved"], @"\Arefs/heads/main\z"),
                    fields["candidate"] == null ? null : ReadVersion(fields["candidate"], @"\Arefs/pull/[1-9][0-9]{0,8}/head\z"),
                    modern ? ReadVersion(fields["sandbox"], @"\Arefs/pull/24/head\z", "prototype/minilife_ai") : null);
            }
            catch (ArgumentException) { throw new LauncherError("JSON inválido no manifesto."); }
            catch (InvalidOperationException) { throw new LauncherError("JSON inválido no manifesto."); }
        }

        public bool SameVersions(Catalog other)
        {
            return SameVersion(Approved, other.Approved) && SameVersion(Candidate, other.Candidate) && SameVersion(Sandbox, other.Sandbox);
        }

        static bool SameVersion(Version a, Version b)
        {
            if (a == null || b == null) return a == b;
            return a.Sha == b.Sha && a.Ref == b.Ref && a.Label == b.Label;
        }
    }

    sealed class GameProfile
    {
        public readonly string Name, Id, Repository, Project;
        public readonly IGameAdapter Adapter;
        public bool Enabled { get { return Adapter != null; } }
        public bool IsSandbox { get { return Id == "minilife"; } }
        public Version Primary(Catalog catalog) { return IsSandbox ? catalog.Sandbox : catalog.Approved; }

        public GameProfile(string name, string id = null, string repository = null, string project = null, IGameAdapter adapter = null)
        {
            Name = name;
            Id = id;
            Repository = repository;
            Project = project;
            Adapter = adapter;
        }
        public override string ToString() { return Name + (Enabled ? "" : " (indisponível)"); }

        public static readonly GameProfile[] All = {
            new GameProfile("MiniMundos", "minimundos", "https://github.com/adilsonsenabio-lang/Minimundos.git", "game", new GodotAdapter()),
            new GameProfile("MiniLife AI", "minilife", "https://github.com/adilsonsenabio-lang/Minimundos.git",
                "prototype/minilife_ai", new GodotAdapter()),
            new GameProfile("meu-pequeno-pet"), new GameProfile("slimepet-liz"),
            new GameProfile("Princesas"), new GameProfile("pequenas-princesas-play")
        };
    }

    sealed class LauncherError : Exception
    {
        public LauncherError(string message) : base(message) { }
    }

    static class Native
    {
        public static string Arguments(IEnumerable<string> values)
        {
            return string.Join(" ", values.Select(value => "\"" +
                Regex.Replace(value, "(\\\\*)\"|(\\\\+)$", match => match.Groups[1].Success
                    ? match.Groups[1].Value + match.Groups[1].Value + "\\\""
                    : match.Value + match.Value) + "\""));
        }

        public static string Find(string configured, params string[] names)
        {
            if (Path.IsPathRooted(configured ?? "") && Path.GetExtension(configured).Equals(".exe", StringComparison.OrdinalIgnoreCase) &&
                File.Exists(configured)) return configured;
            foreach (string folder in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(Path.PathSeparator))
            {
                string directory = folder.Trim().Trim('"');
                if (!Path.IsPathRooted(directory)) continue;
                foreach (string name in names)
                {
                    string path = Path.Combine(directory, name);
                    if (File.Exists(path)) return path;
                }
            }
            return null;
        }

        public static Result Run(string exe, string folder, IEnumerable<string> args, int timeout,
            IDictionary<string, string> environment, Action<Process> started = null, string input = null)
        {
            var info = new ProcessStartInfo(exe, Arguments(args)) {
                WorkingDirectory = folder, UseShellExecute = false, CreateNoWindow = true,
                RedirectStandardOutput = true, RedirectStandardError = true, RedirectStandardInput = input != null,
                StandardOutputEncoding = Encoding.UTF8, StandardErrorEncoding = Encoding.UTF8
            };
            if (environment != null)
                foreach (var item in environment)
                {
                    if (item.Value == null) info.EnvironmentVariables.Remove(item.Key);
                    else info.EnvironmentVariables[item.Key] = item.Value;
                }
            using (var process = Process.Start(info))
            {
                var output = Capture(process.StandardOutput);
                var error = Capture(process.StandardError);
                if (input != null)
                {
                    process.StandardInput.Write(input);
                    process.StandardInput.Close();
                }
                if (started != null)
                {
                    try { started(process); }
                    catch
                    {
                        if (!process.HasExited) process.Kill();
                        process.WaitForExit();
                        throw;
                    }
                }
                if (timeout > 0 && !process.WaitForExit(timeout * 1000))
                {
                    if (!process.HasExited) process.Kill();
                    process.WaitForExit();
                    throw new LauncherError("Tempo limite do processo excedido.");
                }
                process.WaitForExit();
                return new Result(process.ExitCode, output.GetAwaiter().GetResult(), error.GetAwaiter().GetResult());
            }
        }

        static async Task<Output> Capture(StreamReader reader)
        {
            var output = new Output();
            try
            {
                string line;
                while ((line = await reader.ReadLineAsync().ConfigureAwait(false)) != null) output.Append(line);
            }
            catch (IOException) { output.Incomplete = true; }
            return output;
        }
    }

    sealed class Output
    {
        public int Lines, Errors, Warnings;
        public bool Incomplete, Truncated;
        public readonly StringBuilder Text = new StringBuilder();
        public readonly HashSet<string> Sources = new HashSet<string>();
        public readonly HashSet<string> DiagnosticLines = new HashSet<string>();
        public void Append(string line)
        {
            if (line.Trim().Length == 0) return;
            Lines++;
            if (Text.Length + line.Length + Environment.NewLine.Length <= 16384) Text.AppendLine(line);
            else Truncated = true;
            var severity = Regex.Match(line, @"^\s*(SCRIPT ERROR|ERROR|WARNING):", RegexOptions.IgnoreCase);
            if (severity.Success)
            {
                if (severity.Groups[1].Value.Equals("WARNING", StringComparison.OrdinalIgnoreCase)) Warnings++;
                else Errors++;
                DiagnosticLines.Add(severity.Groups[1].Value.ToUpperInvariant() + ": mensagem omitida");
            }
            var banner = Regex.Match(line, @"\AGodot Engine v[0-9A-Za-z.]+(?=\s|\z)");
            if (banner.Success && DiagnosticLines.Count < 32) DiagnosticLines.Add(banner.Value);
            var match = Regex.Match(line, @"^\s*(?:at:\s*)?\w+\s*\((res://[a-zA-Z0-9_./-]+:\d+)\)\s*$");
            if (match.Success && Sources.Count < 32) Sources.Add(match.Groups[1].Value);
        }
    }

    sealed class Result
    {
        public readonly int Code;
        public readonly Output Out, Err;
        public Result(int code, Output output, Output error) { Code = code; Out = output; Err = error; }
    }

    enum RunMode { Normal, HeadlessSmoke, WindowSmoke, Companion }

    interface IGameAdapter
    {
        string CacheFolder { get; }
        void Play(Store store, GameProfile game, Version version, string project, Action<string> status, RunMode mode, Action<TestSession> completed);
    }

    sealed class GodotAdapter : IGameAdapter
    {
        const string MemorySha = "64882b5e2a03587081c7a8dabd6dd0518912b2f2";
        const string SocialSha = "6771b21e0e815d40d93b84696d3f6fb424cfbd46";
        const string SocialScene = "res://pilot/social/social.tscn";
        const string PersistentSha = "913e07f72ea1f5411089ab39a8c581ff0110d58d";
        internal const string MultiSha = "990ca4a185f9d65a45c223f9f2d33daf78599a16";
        const string MultiRef = "refs/pull/82/head";
        internal static readonly Version Ring = new Version("Memória social e ambiental (PR #70)", "refs/pull/70/head", PersistentSha);
        internal static readonly Version Previous = new Version("Memória da dupla (PR #59)", "refs/pull/59/head", MemorySha);
        public string CacheFolder { get { return ".godot"; } }

        internal static Version FromHistory(string sha)
        {
            string reference = null;
            if (sha == PersistentSha) return Ring;
            if (sha == MultiSha) reference = MultiRef;
            if (sha == MemorySha) return Previous;
            if (sha == SocialSha) reference = "refs/pull/50/head";
            return new Version(null, reference, sha);
        }

        internal static bool IsSocial(GameProfile game, Version version)
        {
            return game.Enabled && game.Id == "minimundos" && version != null && version.Sha == SocialSha && version.Ref == "refs/pull/50/head";
        }

        public static bool CanCompanion(GameProfile game, Version version)
        {
            return game.Enabled && game.Id == "minimundos" && game.Project == "game" && version != null &&
                ((version.Ref == Previous.Ref && version.Sha == MemorySha) ||
                 (version.Ref == Ring.Ref && version.Sha == PersistentSha) ||
                 (version.Ref == MultiRef && version.Sha == MultiSha));
        }

        public static IList<string> SessionArguments(GameProfile game, Version version, string project, RunMode mode)
        {
            if (mode == RunMode.Companion && !CanCompanion(game, version))
                throw new LauncherError("Modo companhia indisponível para esta versão.");
            var args = new List<string> { "--path", project };
            if (mode == RunMode.Companion)
                args.AddRange(new[] { "--windowed", "--always-on-top", "--resolution", "480x270", "--max-fps", "30" });
            if (mode == RunMode.HeadlessSmoke) args.AddRange(new[] { "--headless", "--quit-after", "10" });
            if (mode == RunMode.WindowSmoke) args.AddRange(new[] { "--quit-after", "180" });
            if (CanCompanion(game, version) && version.Sha == MultiSha)
                args.Add("res://pilot/multi_persistent/multi_persistent.tscn");
            else if (CanCompanion(game, version)) args.Add(version.Sha == PersistentSha
                ? "res://pilot/ring/ring_persistent.tscn" : "res://pilot/memory/memory.tscn");
            else if (IsSocial(game, version)) args.Add(SocialScene);
            return args;
        }

        // Os dois sidecars ausentes no commit #70 são gerados pelo editor 4.7.2.
        // Só arquivar saídas desta importação; o verificador Git permanece estrito.
        static readonly KeyValuePair<string, string>[] RingImportOutputs = {
            new KeyValuePair<string, string>("ring_smoke.gd.uid", "uid://y8e0llabgo7c"),
            new KeyValuePair<string, string>("ring_learning_smoke.gd.uid", "uid://c7nsuj4wplpam")
        };

        public void Play(Store store, GameProfile game, Version version, string project, Action<string> status, RunMode mode, Action<TestSession> completed)
        {
            var args = SessionArguments(game, version, project, mode);
            string godot = Native.Find(store.Read("godot.txt"), "godot4.exe", "godot.exe");
            if (godot == null) throw new LauncherError("Godot ausente. Use Selecionar Godot para indicar um executável existente.");
            ProjectPaths.VerifyProject(project, game.IsSandbox);
            status("Verificando o executável Godot…");
            var cache = store.Folder("cache", game.Id, version.Sha);
            var saves = store.Folder("saves", game.Id, version.Sha);
            if (game.IsSandbox)
                ProjectPaths.RequirePlainPath(saves, Path.Combine(saves, "MiniMundos_MiniLife_Sandbox"));
            var environment = new Dictionary<string, string> {
                { "APPDATA", saves }, { "LOCALAPPDATA", cache }
            };
            if (CanCompanion(game, version) && version.Sha == MultiSha)
            {
                ProjectPaths.RequirePlainPath(Path.GetPathRoot(store.Root), Path.Combine(saves, "Godot", "app_userdata", "MiniMundos", "minilife_multi_persistent_v1"));
                ProjectPaths.RequirePlainPath(Path.GetPathRoot(store.Root), cache);
                environment["MINIMUNDOS_LAUNCHER_ROOT"] = store.Root;
                environment["MINIMUNDOS_LAUNCHER_SHA"] = version.Sha;
            }
            var probe = Native.Run(godot, store.Root, new[] { "--version" }, 10, environment);
            string engineVersion = probe.Out.Text.ToString().Trim();
            if (probe.Code != 0 || !Regex.IsMatch(engineVersion, @"\A4\.\d+(?:\.\d+)?\.[\w.]+\z"))
                throw new LauncherError("Selecione um executável Godot 4.x.");
            string marker = Path.Combine(cache, "imported.txt");
            bool imported = false;
            if (!Directory.Exists(Path.Combine(project, CacheFolder)) || store.Read(marker) != engineVersion)
            {
                bool ring = version.Sha == PersistentSha && CanCompanion(game, version);
                if (ring)
                    foreach (var item in RingImportOutputs)
                    {
                        var path = Path.Combine(project, "tests", item.Key);
                        ProjectPaths.RequirePlainPath(project, path);
                        if (File.Exists(path) || Directory.Exists(path)) throw new LauncherError("Saída de importação #70 já ocupada.");
                    }
                status("Preparando recursos do Godot para esta versão…");
                var import = Native.Run(godot, project, new[] { "--headless", "--path", project, "--editor", "--import" },
                    180, environment, store.MarkEngine);
                store.VerifyEngine("Importação", version.Sha, import);
                if (ring)
                {
                    var archive = store.Folder("cache", game.Id, version.Sha, "import-" + Guid.NewGuid().ToString("N"));
                    foreach (var item in RingImportOutputs)
                    {
                        var path = Path.Combine(project, "tests", item.Key);
                        ProjectPaths.RequirePlainPath(project, path);
                        var info = new FileInfo(path);
                        if (!info.Exists) continue;
                        byte[] expected = Encoding.ASCII.GetBytes(item.Value + "\n");
                        if (info.Length != expected.Length || !File.ReadAllBytes(path).SequenceEqual(expected))
                            throw new LauncherError("Metadado inesperado na importação #70. Cópia preservada.");
                        File.Move(path, Path.Combine(archive, item.Key));
                    }
                }
                store.Write(marker, engineVersion);
                imported = true;
            }
            status((mode == RunMode.Companion ? "Companhia em execução · " : "Em execução · ") + version.Sha);
            store.Log("Início da sessão Godot | SHA " + version.Sha);
            var timer = Stopwatch.StartNew();
            var result = Native.Run(godot, project, args, mode == RunMode.Normal || mode == RunMode.Companion ? 0 : 90, environment, store.MarkEngine);
            timer.Stop();
            if (completed != null)
                completed(new TestSession(game.Id, version.Sha, engineVersion, (long)timer.Elapsed.TotalSeconds, imported, result));
            store.VerifyEngine("Sessão", version.Sha, result);
        }
    }

    sealed class Store
    {
        const string CatalogUrl = "https://raw.githubusercontent.com/adilsonsenabio-lang/Minimundos/main/tools/test-launcher/manifest.json";
        public readonly string Root;

        public Store(string root) { Root = root; Folder("logs"); }
        public static string ExtendedPath(string path)
        {
            if (path.StartsWith(@"\\?\", StringComparison.Ordinal)) return path;
            string full = Path.GetFullPath(path);
            return full.StartsWith(@"\\", StringComparison.Ordinal) ? @"\\?\UNC\" + full.Substring(2) : @"\\?\" + full;
        }

        public static void DeleteTemporaryTree(string path)
        {
            var folder = new DirectoryInfo(ExtendedPath(path));
            if (!folder.Exists) return;
            if ((folder.Attributes & FileAttributes.ReparsePoint) == 0)
            {
                foreach (var file in folder.GetFiles())
                {
                    if ((file.Attributes & (FileAttributes.ReadOnly | FileAttributes.ReparsePoint)) == FileAttributes.ReadOnly)
                        file.Attributes &= ~FileAttributes.ReadOnly;
                    file.Delete();
                }
                foreach (var child in folder.GetDirectories()) DeleteTemporaryTree(child.FullName);
            }
            folder.Delete();
        }
        public string Folder(params string[] parts)
        {
            string folder = Path.Combine(Root, Path.Combine(parts));
            ProjectPaths.RequirePlainPath(Root, folder);
            return Directory.CreateDirectory(folder).FullName;
        }
        public string Read(string name)
        {
            string file = Path.Combine(Root, name);
            return File.Exists(file) ? File.ReadAllText(file) : null;
        }
        public void Write(string name, string text)
        {
            string path = Path.Combine(Root, name);
            string temp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                File.WriteAllText(temp, text);
                if (File.Exists(path)) File.Replace(temp, path, null);
                else File.Move(temp, path);
            }
            finally { File.Delete(temp); }
        }
        public FileStream Lock() { return new FileStream(Path.Combine(Root, "launcher.lock"), FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None); }
        public void Log(string message)
        {
            File.AppendAllText(Path.Combine(Root, "logs", "launcher.log"), DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + " " + message + Environment.NewLine);
        }
        public void VerifyEngine(string stage, string sha, Result result)
        {
            int errors = result.Out.Errors + result.Err.Errors;
            Log(string.Format("{0} {1} | código {2} | stdout: {3} linhas | stderr: {4} linhas | erros Godot: {5}",
                stage, sha, result.Code, result.Out.Lines, result.Err.Lines, errors));
            LogOutput("stdout", result.Out);
            LogOutput("stderr", result.Err);
            if (result.Code != 0 || errors != 0 || result.Out.Incomplete || result.Err.Incomplete)
                throw new LauncherError(stage + " do Godot encerrou com erros. Consulte os logs.");
        }

        void LogOutput(string stream, Output output)
        {
            foreach (string line in output.DiagnosticLines) Log("  " + stream + " | " + line);
            foreach (string source in output.Sources) Log("  " + stream + " | origem Godot: " + source);
        }

        public void MarkEngine(Process process)
        {
            if (!process.HasExited) Write("engine.txt", process.Id + ":" + process.StartTime.ToUniversalTime().Ticks);
        }

        void EnsureEngineClosed()
        {
            var marker = (Read("engine.txt") ?? "").Split(':');
            int pid;
            long ticks;
            if (marker.Length != 2 || !int.TryParse(marker[0], out pid) || !long.TryParse(marker[1], out ticks)) return;
            try
            {
                using (var process = Process.GetProcessById(pid))
                    if (!process.HasExited && process.StartTime.ToUniversalTime().Ticks == ticks)
                        throw new LauncherError("Uma sessão Godot do launcher ainda está aberta. Feche-a antes de continuar.");
            }
            catch (ArgumentException) { }
            catch (InvalidOperationException) { }
        }

        public Catalog GetCatalog()
        {
            using (var reader = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("LauncherManifest")))
            {
                var bundled = Catalog.Parse(reader.ReadToEnd());
                string local = Read("manifest.json");
                if (local == null || Encoding.UTF8.GetByteCount(local) > 16384) return bundled;
                try
                {
                    var cached = Catalog.Parse(local);
                    return cached.SameVersions(bundled) && cached.Revision > bundled.Revision ? cached : bundled;
                }
                catch (LauncherError) { return bundled; }
            }
        }

        public Catalog RefreshCatalog(Catalog current)
        {
            string cli = Native.Find(null, "gh.exe");
            return RefreshCatalog(current, FetchPublicCatalog, cli == null ? (Func<Result>)null :
                () => Native.Run(cli, Root, new[] { "api", "--hostname", "github.com", "--header",
                    "Accept: application/vnd.github.raw+json",
                    "repos/adilsonsenabio-lang/Minimundos/contents/tools/test-launcher/manifest.json?ref=main" },
                    25, new Dictionary<string, string> {
                        { "GH_PROMPT_DISABLED", "1" }, { "GH_DEBUG", null }, { "GH_NO_UPDATE_NOTIFIER", "1" }
                    }));
        }

        static string FetchPublicCatalog()
        {
            var request = (HttpWebRequest)WebRequest.Create(CatalogUrl);
            request.AllowAutoRedirect = false;
            request.Timeout = request.ReadWriteTimeout = 20000;
            using (var response = (HttpWebResponse)request.GetResponse())
            using (var reader = new StreamReader(response.GetResponseStream(), new UTF8Encoding(false, true)))
            {
                var chars = new char[16385];
                int count = reader.ReadBlock(chars, 0, chars.Length);
                if (response.StatusCode != HttpStatusCode.OK || count == chars.Length)
                    throw new LauncherError("Resposta de catálogo inesperada.");
                return new string(chars, 0, count);
            }
        }

        public Catalog RefreshCatalog(Catalog current, Func<string> publicRead, Func<Result> authenticatedRead)
        {
            string json;
            try { json = publicRead(); }
            catch (WebException)
            {
                if (authenticatedRead == null)
                    throw new LauncherError("Catálogo público indisponível e GitHub CLI ausente. Catálogo local preservado.");
                Result response;
                try { response = authenticatedRead(); }
                catch (IOException) { throw PrivateCatalogUnavailable(); }
                catch (System.ComponentModel.Win32Exception) { throw PrivateCatalogUnavailable(); }
                catch (LauncherError) { throw PrivateCatalogUnavailable(); }
                if (response.Code != 0)
                {
                    var code = Regex.Match(response.Err.Text.ToString(), @"HTTP (401|403|404)\b");
                    string reason = code.Success ? "HTTP " + code.Groups[1].Value : "autenticação ou rede indisponível";
                    throw new LauncherError("Catálogo GitHub: " + reason + ". Confira o acesso no gh. Catálogo local preservado.");
                }
                if (response.Out.Truncated || response.Out.Incomplete)
                    throw new LauncherError("Resposta autenticada incompleta ou excessiva. Catálogo local preservado.");
                json = response.Out.Text.ToString();
            }
            catch (IOException) { throw new LauncherError("Leitura do catálogo falhou. Catálogo local preservado."); }
            catch (DecoderFallbackException) { throw new LauncherError("Codificação de catálogo inválida. Catálogo local preservado."); }

            if (json == null || Encoding.UTF8.GetByteCount(json) > 16384)
                throw new LauncherError("Resposta de catálogo excessiva. Catálogo local preservado.");
            var next = Catalog.Parse(json);
            if (next.Sandbox == null || next.Revision < current.Revision ||
                !next.SameVersions(current))
                throw new LauncherError("Catálogo obsoleto, incompatível ou com revisão reutilizada.");
            if (next.Revision > current.Revision) Write("manifest.json", json);
            return next;
        }

        static LauncherError PrivateCatalogUnavailable()
        {
            return new LauncherError("Não foi possível consultar o catálogo autenticado. Catálogo local preservado.");
        }

        public string[] History(GameProfile game)
        {
            return (Read(game.Id + "-history.txt") ?? "").Split(new[] { '\n' }, StringSplitOptions.RemoveEmptyEntries);
        }

        void RequireCompletedMultiMigration(GameProfile game, Version version)
        {
            if (game.Id != "minimundos" || version.Sha != GodotAdapter.MultiSha) return;
            var receipt = Path.Combine(Root, "backup-par-70-para-82", "concluida.txt");
            var target = Path.Combine(Root, "saves", game.Id, version.Sha, "Godot",
                "app_userdata", "MiniMundos", "minilife_multi_persistent_v1");
            var anchor = Path.GetPathRoot(Root);
            ProjectPaths.RequirePlainPath(anchor, receipt);
            ProjectPaths.RequirePlainPath(anchor, target);
            var info = new FileInfo(receipt);
            if (!info.Exists || info.Length != GodotAdapter.MultiSha.Length ||
                File.ReadAllText(receipt, Encoding.ASCII) != GodotAdapter.MultiSha || !Directory.Exists(target))
                throw new LauncherError("Migração incompleta. A #82 exige o recibo e o perfil de destino. Preserve os arquivos existentes.");
        }

        public string Play(GameProfile game, Version version, bool rollback, Action<string> status, RunMode mode = RunMode.Normal, Action<TestSession> completed = null)
        {
            if (mode == RunMode.Companion && (rollback || !GodotAdapter.CanCompanion(game, version)))
                throw new LauncherError("Modo companhia indisponível para esta versão.");
            EnsureEngineClosed();
            var history = History(game);
            if (rollback)
            {
                if (history.Length < 2 || !Catalog.ValidSha(history[1]))
                    throw new LauncherError("A versão anterior ficará disponível após jogar duas versões com sucesso.");
                version = GodotAdapter.FromHistory(history[1]);
            }
            if (!game.Enabled || version == null || !Catalog.ValidSha(version.Sha))
                throw new LauncherError("Versão indisponível.");
            RequireCompletedMultiMigration(game, version);
            string git = Native.Find(null, "git.exe");
            if (git == null) throw new LauncherError("Git ausente no PATH. Configure o Git existente e reabra o launcher.");
            status("Verificando a cópia de teste… Se necessário, baixando do GitHub.");
            string project = new Versions(this, git, game).Get(version, !rollback);
            game.Adapter.Play(this, game, version, project, status, mode, completed);
            if (mode != RunMode.Companion && history.FirstOrDefault() != version.Sha)
                Write(game.Id + "-history.txt", version.Sha + "\n" + history.FirstOrDefault());
            return version.Sha;
        }
    }

    static class ProjectPaths
    {
        public static string Resolve(string root, string relative)
        {
            if (relative != "game" && relative != "prototype/minilife_ai")
                throw new LauncherError("Subpasta do projeto não autorizada.");
            string project = Path.Combine(root, relative);
            RequirePlainPath(root, Path.Combine(project, "project.godot"));
            RequirePlainPath(root, Path.Combine(project, ".godot"));
            return project;
        }

        public static void RequirePlainPath(string root, string path)
        {
            string basePath = Path.GetFullPath(root);
            string full = Path.GetFullPath(path);
            string prefix = basePath.TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
            if (full != basePath && !full.StartsWith(prefix, StringComparison.OrdinalIgnoreCase))
                throw new LauncherError("Caminho fora da cópia de teste.");
            for (string item = full; ; item = Path.GetDirectoryName(item))
            {
                try
                {
                    if ((File.GetAttributes(item) & FileAttributes.ReparsePoint) != 0)
                        throw new LauncherError("Link ou ponto de redirecionamento na cópia de teste.");
                }
                catch (FileNotFoundException) { }
                catch (DirectoryNotFoundException) { }
                if (string.Equals(item, basePath, StringComparison.OrdinalIgnoreCase)) break;
            }
        }

        public static void VerifyProject(string project, bool sandbox)
        {
            string file = Path.Combine(project, "project.godot");
            if (!File.Exists(file)) throw new LauncherError("Arquivo project.godot ausente.");
            if (sandbox)
            {
                string settings = File.ReadAllText(file);
                if (!Regex.IsMatch(settings, "(?m)^config/use_custom_user_dir=true\r?$") ||
                    !Regex.IsMatch(settings, "(?m)^config/custom_user_dir_name=\"MiniMundos_MiniLife_Sandbox\"\r?$"))
                    throw new LauncherError("Diretório de save do sandbox não corresponde ao alvo autorizado.");
            }
        }
    }

    sealed class Versions
    {
        readonly Store store;
        readonly string git;
        readonly GameProfile game;
        public Versions(Store store, string git, GameProfile game) { this.store = store; this.git = git; this.game = game; }

        Result Git(string folder, string step, params string[] args)
        {
            var options = new[] { "-c", "http.sslVerify=true", "-c", "http.followRedirects=false",
                "-c", "http." + game.Repository + ".sslVerify=true", "-c", "http." + game.Repository + ".followRedirects=false",
                "-c", "core.autocrlf=false", "-c", "core.symlinks=false", "-c", "core.hooksPath=" + Path.Combine(store.Root, "hooks-disabled") };
            var environment = new Dictionary<string, string> {
                { "GIT_TERMINAL_PROMPT", "0" }, { "GCM_INTERACTIVE", "never" }, { "GIT_SSL_NO_VERIFY", null },
                { "GIT_ALLOW_PROTOCOL", "https" }, { "GIT_TRACE", "0" }, { "GIT_TRACE_CURL", "0" },
                { "GIT_DIR", null }, { "GIT_WORK_TREE", null }, { "GIT_COMMON_DIR", null }, { "GIT_INDEX_FILE", null },
                { "GIT_OBJECT_DIRECTORY", null }, { "GIT_ALTERNATE_OBJECT_DIRECTORIES", null },
                { "GIT_CONFIG_COUNT", null }, { "GIT_CONFIG_PARAMETERS", null }, { "GIT_NAMESPACE", null }
            };
            var result = Native.Run(git, folder, options.Concat(args), 120, environment);
            if (result.Code != 0) throw new LauncherError(string.Format("Git: {0} falhou (código {1}).", step, result.Code));
            return result;
        }

        internal static void VerifyCandidateTip(Version version, string tip)
        {
            if (tip != version.Sha)
                throw new LauncherError("O SHA da candidata mudou no GitHub. Aguarde um manifesto autorizado.");
        }

        public string Get(Version version, bool install)
        {
            string versions = store.Folder("versions", game.Id);
            string checkout = Path.Combine(versions, version.Sha);
            ProjectPaths.RequirePlainPath(store.Root, checkout);
            if (!Directory.Exists(checkout))
            {
                if (!install) throw new LauncherError("A versão anterior não está no cache.");
                string stage = Path.Combine(versions, "pending-" + Guid.NewGuid().ToString("N"));
                Directory.CreateDirectory(stage);
                try
                {
                    Git(stage, "preparação da cópia", "init", "--quiet", "--template=");
                    string remote = Git(stage, "verificação da origem", "ls-remote", "--get-url", game.Repository).Out.Text.ToString().Trim();
                    if (remote != game.Repository) throw new LauncherError("A configuração local do Git redireciona o repositório autorizado.");
                    Git(stage, "download do GitHub", "fetch", "--quiet", "--no-tags", game.Repository, version.Ref);
                    string tip = Git(stage, "leitura do SHA", "rev-parse", "--verify", "FETCH_HEAD^{commit}").Out.Text.ToString().Trim();
                    if (version.Ref == "refs/heads/main")
                        Git(stage, "verificação do SHA aprovado em main", "merge-base", "--is-ancestor", version.Sha, tip);
                    else
                        VerifyCandidateTip(version, tip);
                    Git(stage, "extração da versão", "checkout", "--quiet", "--detach", version.Sha);
                    Verify(stage, version);
                    Directory.Move(stage, checkout);
                }
                finally
                {
                    Store.DeleteTemporaryTree(stage);
                }
            }
            return Verify(checkout, version);
        }

        internal static bool KnownGodotMetadata(string checkout, Output changes)
        {
            if (changes.Truncated || changes.Incomplete || changes.Lines > 2) return false;
            foreach (string line in changes.Text.ToString().Split(new[] { Environment.NewLine }, StringSplitOptions.RemoveEmptyEntries))
            {
                string uid;
                switch (line)
                {
                    case "?? game/tests/lab_smoke.gd.uid": uid = "uid://dqsv6hjfqg7ll"; break;
                    case "?? game/tests/social_smoke.gd.uid": uid = "uid://deh304ettlrxo"; break;
                    default: return false;
                }
                string file = Path.Combine(checkout, line.Substring(3));
                ProjectPaths.RequirePlainPath(checkout, file);
                var info = new FileInfo(file);
                byte[] expected = Encoding.ASCII.GetBytes(uid + "\n");
                if (!info.Exists || info.Length != expected.Length || !File.ReadAllBytes(file).SequenceEqual(expected))
                    return false;
            }
            return true;
        }

        string Verify(string checkout, Version version)
        {
            ProjectPaths.RequirePlainPath(checkout, Path.Combine(checkout, ".git"));
            if (!Directory.Exists(Path.Combine(checkout, ".git"))) throw new LauncherError("Cópia de teste incompleta.");
            string actual = Git(checkout, "verificação da cópia", "rev-parse", "--verify", "HEAD^{commit}").Out.Text.ToString().Trim();
            if (actual != version.Sha) throw new LauncherError("A cópia de teste tem um SHA diferente da versão autorizada.");
            var changes = Git(checkout, "verificação de alterações locais", "status", "--porcelain", "--untracked-files=all", "--ignored",
                "--", ".", ":(exclude)" + game.Project + "/" + game.Adapter.CacheFolder);
            if (changes.Out.Incomplete || (changes.Out.Lines != 0 &&
                !((GodotAdapter.CanCompanion(game, version) || GodotAdapter.IsSocial(game, version)) && KnownGodotMetadata(checkout, changes.Out))))
                throw new LauncherError("A cópia de teste contém alterações locais. Ela foi preservada.");
            var tracked = Git(checkout, "verificação dos arquivos versionados", "diff", "--name-only", "HEAD", "--");
            if (tracked.Out.Lines != 0) throw new LauncherError("A cópia de teste contém alterações locais. Ela foi preservada.");
            string project = ProjectPaths.Resolve(checkout, game.Project);
            ProjectPaths.VerifyProject(project, game.IsSandbox);
            return project;
        }
    }
}

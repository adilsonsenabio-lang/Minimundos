using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Web.Script.Serialization;

namespace MiniMundos.Launcher
{
    static class Tests
    {
        static readonly string Self = Assembly.GetExecutingAssembly().Location;
        static readonly string Root = Path.Combine(Path.GetTempPath(), "MiniMundos fixtures " + Guid.NewGuid().ToString("N"));

        static int Main(string[] args)
        {
            Console.OutputEncoding = new UTF8Encoding(false);
            if (args.Length > 0 && args[0] != "--reports") return Child(args);
            string originalPath = Environment.GetEnvironmentVariable("PATH");
            try
            {
                RunReports();
                RunCatalog();
                RunCompanion();
                CheckGodotMetadata();
                CheckMultiMigrationGate();
                if (args.Length == 0) Run();
                return 0;
            }
            catch (Exception error) { Console.Error.WriteLine(error); return 1; }
            finally
            {
                Environment.SetEnvironmentVariable("PATH", originalPath);
                if (Path.DirectorySeparatorChar == '/') Directory.Delete(Root, true);
                else Store.DeleteTemporaryTree(Root);
            }
        }

        sealed class ReachedCheckout : Exception { }

        static void CheckMultiMigrationGate()
        {
            var store = new Store(Path.Combine(Root, "multi-migration-gate"));
            var game = GameProfile.All[0];
            var multi = GodotAdapter.FromHistory(GodotAdapter.MultiSha);
            var folder = Path.Combine(store.Root, "backup-par-70-para-82");
            var receipt = Path.Combine(folder, "concluida.txt");
            var saves = Path.Combine(store.Root, "saves");
            var target = Path.Combine(saves, game.Id, multi.Sha, "Godot", "app_userdata",
                "MiniMundos", "minilife_multi_persistent_v1");
            Action<string> reached = _ => { throw new ReachedCheckout(); };
            Action<bool> refusesBoth = empty => {
                foreach (var mode in new[] { RunMode.Normal, RunMode.Companion })
                    Refuses(() => store.Play(game, multi, false, reached, mode), "Migração incompleta");
                Assert(!Directory.Exists(Path.Combine(store.Root, "versions")) &&
                    !Directory.Exists(Path.Combine(store.Root, "cache")) && store.Read("engine.txt") == null,
                    "recusa ocorre antes de checkout, cache e Godot");
                if (empty) Assert(!Directory.Exists(saves), "recusa não cria o destino da migração");
            };
            using (store.Lock())
            {
                refusesBoth(true);                                      // Sem pasta de backup.
                Directory.CreateDirectory(folder);
                refusesBoth(true);                                      // Backup sem recibo.
                File.WriteAllText(receipt, new string('0', 40));
                refusesBoth(true);                                      // Recibo de outro SHA.
                File.WriteAllText(receipt, multi.Sha + "\n");
                refusesBoth(true);                                      // Recibo com bytes adicionais.
                File.WriteAllText(receipt, multi.Sha);
                refusesBoth(true);                                      // Recibo válido, destino ausente.
                Directory.CreateDirectory(target);
                string sentinel = Path.Combine(target, "sentinela.txt");
                File.WriteAllText(sentinel, "preservar");
                File.WriteAllText(receipt, new string('0', 40));
                refusesBoth(false);                                     // Perfil ocupado com recibo inválido.
                Assert(File.ReadAllText(sentinel) == "preservar", "a trava não altera o perfil existente");
                store.Write(game.Id + "-history.txt", GodotAdapter.Ring.Sha + "\n" + multi.Sha);
                Refuses(() => store.Play(game, null, true, reached), "Migração incompleta");
                File.WriteAllText(receipt, multi.Sha);
                foreach (var mode in new[] { RunMode.Normal, RunMode.Companion })
                {
                    try { store.Play(game, multi, false, reached, mode); }
                    catch (ReachedCheckout) { continue; }
                    throw new Exception("Recibo correto e destino devem liberar a verificação da cópia.");
                }
                File.WriteAllText(receipt, new string('0', 40));
                try { store.Play(game, GodotAdapter.Ring, false, reached); }
                catch (ReachedCheckout) { Console.WriteLine("PASS trava #82: 13 recusas, 3 passagens e nenhuma gravação no perfil."); return; }
                throw new Exception("#70 deve continuar disponível.");
            }
        }

        static void CheckGodotMetadata()
        {
            string checkout = Path.Combine(Root, "metadata");
            string tests = Directory.CreateDirectory(Path.Combine(checkout, "game", "tests")).FullName;
            string lab = Path.Combine(tests, "lab_smoke.gd.uid");
            File.WriteAllText(lab, "uid://dqsv6hjfqg7ll\n");
            File.WriteAllText(Path.Combine(tests, "social_smoke.gd.uid"), "uid://deh304ettlrxo\n");
            var status = new Output();
            status.Append("?? game/tests/lab_smoke.gd.uid");
            status.Append("?? game/tests/social_smoke.gd.uid");
            for (int i = 0; i < 2; i++)
                Assert(Versions.KnownGodotMetadata(checkout, status), "validação repetida preserva os dois UIDs reconhecidos");
            File.WriteAllText(lab, "uid://deh304ettlrxo\n");
            Assert(!Versions.KnownGodotMetadata(checkout, status), "UID divergente bloqueia");
            File.WriteAllText(lab, "uid://dqsv6hjfqg7ll\n");
            status.Append("?? game/tests/other.uid");
            Assert(!Versions.KnownGodotMetadata(checkout, status), "arquivo adicional bloqueia");
            var tracked = new Output();
            tracked.Append(" M game/tests/lab_smoke.gd.uid");
            Assert(!Versions.KnownGodotMetadata(checkout, tracked), "alteração versionada bloqueia");
        }

        static void RunCompanion()
        {
            using (var reader = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("LauncherManifest")))
            {
                var catalog = Catalog.Parse(reader.ReadToEnd());
                var mini = GameProfile.All[0];
                var sandbox = GameProfile.All[1];
                var memory = catalog.Candidate;
                var previous = GodotAdapter.FromHistory("6771b21e0e815d40d93b84696d3f6fb424cfbd46");
                Assert(!GodotAdapter.CanCompanion(mini, previous) && GodotAdapter.SessionArguments(mini, previous, "game", RunMode.Normal).Last() == "res://pilot/social/social.tscn", "rollback social conserva a cena");
                const string project = "C:/Pasta com espaços/game";
                Assert(GodotAdapter.SessionArguments(mini, GodotAdapter.FromHistory(GodotAdapter.Previous.Sha), project, RunMode.Normal).Last() == "res://pilot/memory/memory.tscn", "rollback #59 conserva a cena");
                Assert(GodotAdapter.SessionArguments(mini, GodotAdapter.Ring, project, RunMode.Normal).Last() == "res://pilot/ring/ring_persistent.tscn", "rollback #70 conserva a cena");
                const string scene = "res://pilot/multi_persistent/multi_persistent.tscn";
                Assert(GodotAdapter.SessionArguments(mini, GodotAdapter.FromHistory(memory.Sha), project, RunMode.Normal).Last() == scene, "rollback da memória conserva a cena");
                var expected = new[] { "--path", project, "--windowed", "--always-on-top", "--resolution",
                    "480x270", "--max-fps", "30", scene };
                Assert(GodotAdapter.CanCompanion(mini, memory), "companhia habilitada para candidata de memória fixa");
                Assert(GodotAdapter.SessionArguments(mini, memory, project, RunMode.Companion).SequenceEqual(expected),
                    "modo companhia usa a cena e os quatro parâmetros da prévia Windows");
                Assert(GodotAdapter.SessionArguments(mini, memory, project, RunMode.Normal).SequenceEqual(
                    new[] { "--path", project, scene }), "modo normal não herda parâmetros de companhia");
                Assert(GodotAdapter.SessionArguments(mini, catalog.Approved, project, RunMode.Normal).SequenceEqual(
                    new[] { "--path", project }), "M0 mantém a cena de entrada do projeto");
                Refuses(() => GodotAdapter.SessionArguments(sandbox, memory, project, RunMode.Companion), "indisponível");
                Refuses(() => GodotAdapter.SessionArguments(mini, catalog.Approved, project, RunMode.Companion), "indisponível");
                Refuses(() => GodotAdapter.SessionArguments(mini, new Version(memory.Label, "refs/pull/51/head", memory.Sha),
                    project, RunMode.Companion), "indisponível");
                Assert(!GodotAdapter.CanCompanion(mini, null), "companhia indisponível sem candidata");
            }
        }

        static Result Response(int code, string value = "")
        {
            var output = new Output();
            output.Append(value);
            return new Result(code, output, new Output());
        }

        static void RunReports()
        {
            var store = new Store(Root);
            const string sha = "a6743ac61a07918456faa19de7632a2da4fa97c0";
            var diagnostics = new Output();
            diagnostics.Append("ERROR: caminho local oculto");
            diagnostics.Append("WARNING: dado oculto");
            var session = new TestSession("minimundos", sha, "4.7.2.stable.fixture", 21, true,
                new Result(2, diagnostics, new Output()));
            var report = new OwnerReport(session, 1, "A câmera pausou.");
            Assert(report.Text.Contains("[OWNER_TEST]") && report.Text.Contains("Encontrei problema") &&
                report.Text.Contains("21 s") && report.Text.Contains("1 erro(s), 1 aviso(s)") &&
                report.Text.Contains("câmera") && !report.Text.Contains("oculto"),
                "resumo técnico e avaliação sem stdout bruto");
            Refuses(() => new OwnerReport(session, 0, "C:\\Users\\secret"), "texto simples");
            Refuses(() => new OwnerReport(session, 0, "nome@example.com"), "texto simples");
            Refuses(() => new OwnerReport(session, 0, "https://example.com"), "texto simples");
            Refuses(() => new OwnerReport(session, 0, new string('x', 30)), "texto simples");
            Refuses(() => new TestSession("minimundos", "invalido", "4.7.2.stable.fixture", 0, false,
                Response(0)), "Metadados inválidos");
            var local = new OwnerReport(new TestSession("minimundos", new string('a', 40),
                "4.7.2.stable.fixture", 0, false, Response(0)), 2, "");
            Assert(local.Destination == null && File.ReadAllText(ReportDelivery.Save(store, local)) == local.Text,
                "SHA fora do catálogo pode ser salvo offline");
            var denied = new ReportDelivery(store, (args, input) => { throw new Exception("gh inesperado"); });
            Refuses(() => denied.Send(report, report.Destination, false), "confirmação");
            Refuses(() => denied.Send(report, "https://github.com/outro/repo/issues/10", true), "destino");
            Refuses(() => denied.Send(local, report.Destination, true), "destino");
            var unauthenticated = new ReportDelivery(store, (args, input) => Response(1));
            Refuses(() => unauthenticated.Send(report, report.Destination, true), "Autenticação");
            var offline = new ReportDelivery(store, (args, input) => Response(args[0] == "auth" ? 0 : 1));
            Refuses(() => offline.Send(report, report.Destination, true), "duplicatas");
            Assert(File.Exists(Path.Combine(Root, "reports", report.Id + ".txt")),
                "fallback preserva conteúdo mesmo com falha de autenticação ou rede");

            int posts = 0;
            bool posted = false;
            string receipt = report.Destination + "#issuecomment-42";
            var retriable = new ReportDelivery(store, (args, input) =>
            {
                if (args.Contains("POST"))
                {
                    posts++;
                    posted = true;
                    Assert(new JavaScriptSerializer().Deserialize<ReportPayload>(input).body == report.Text,
                        "payload JSON conserva texto e acentos");
                    return Response(1);
                }
                if (args.Contains("--paginate"))
                    return Response(0, posted ? receipt : "");
                return Response(0);
            });
            Refuses(() => retriable.Send(report, report.Destination, true), "Envio não confirmado");
            Assert(retriable.Send(report, report.Destination, true) == receipt && posts == 1,
                "nova tentativa recupera o comentário sem duplicar POST");
            Assert(denied.Send(report, report.Destination, true) == receipt, "recibo local evita rede");
            var wrongReceipt = new ReportDelivery(store, (args, input) =>
                Response(0, args.Contains("POST") ? "https://example.com/issuecomment-42" : ""));
            var another = new OwnerReport(new TestSession("minimundos", sha, "4.7.2.stable.fixture", 0,
                false, Response(0)), 0, "");
            Refuses(() => wrongReceipt.Send(another, another.Destination, true), "URL de comentário válida");
            var success = new ReportDelivery(store, (args, input) => Response(0, args.Contains("POST") ? receipt : ""));
            Assert(success.Send(another, another.Destination, true) == receipt, "POST confirmado por URL permitida");
        }

        public sealed class ReportPayload
        {
            public string body { get; set; }
        }

        static void RunCatalog()
        {
            var store = new Store(Path.Combine(Root, "catalog-tests"));
            var bundled = store.GetCatalog();
            string json;
            using (var reader = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("LauncherManifest")))
                json = reader.ReadToEnd();
            Assert(bundled.Sandbox != null && bundled.Approved.Sha != bundled.Sandbox.Sha
                && bundled.Candidate.Sha != bundled.Sandbox.Sha, "M0, M1 e MiniLife no manifesto");
            Refuses(() => Catalog.Parse(json.Replace("prototype/minilife_ai", "../minilife_ai")), "Subpasta");
            Refuses(() => Catalog.Parse(json.Replace("refs/pull/24/head", "refs/pull/23/head")), "referência");
            Refuses(() => Catalog.Parse(json.Replace(bundled.Sandbox.Sha, "sha-inválido")), "SHA inválido");
            Versions.VerifyCandidateTip(bundled.Sandbox, bundled.Sandbox.Sha);
            Refuses(() => Versions.VerifyCandidateTip(bundled.Sandbox, bundled.Approved.Sha), "SHA da candidata mudou");
            Refuses(() => ProjectPaths.Resolve(store.Root, "../fora"), "Subpasta");
            Refuses(() => ProjectPaths.RequirePlainPath(store.Root, Path.Combine(store.Root, "..", "fora")), "fora");
            var sandboxPath = store.Folder("versions", "minilife", bundled.Sandbox.Sha, "prototype", "minilife_ai");
            File.WriteAllText(Path.Combine(sandboxPath, "project.godot"), "config_version=5");
            Refuses(() => ProjectPaths.VerifyProject(sandboxPath, true), "não corresponde");
            File.WriteAllText(Path.Combine(sandboxPath, "project.godot"),
                "config/use_custom_user_dir=true\nconfig/custom_user_dir_name=\"MiniMundos_MiniLife_Sandbox\"\n");
            ProjectPaths.VerifyProject(sandboxPath, true);
            Assert(store.Folder("saves", "minilife", bundled.Sandbox.Sha) !=
                store.Folder("saves", "minimundos", bundled.Sandbox.Sha)
                && store.Folder("cache", "minilife", bundled.Sandbox.Sha) !=
                store.Folder("cache", "minilife", bundled.Approved.Sha), "separação por alvo e revisão");

            Func<string> unavailable = () => { throw new System.Net.WebException("simulado"); };
            Assert(store.RefreshCatalog(bundled, () => json, null).SameVersions(bundled), "catálogo público válido");
            Refuses(() => store.RefreshCatalog(bundled, () => "{}", null), "Esquema");
            Refuses(() => store.RefreshCatalog(bundled, unavailable, null), "CLI ausente");
            foreach (int status in new[] { 401, 403, 404 })
            {
                var error = new Output();
                error.Append("gh: erro (HTTP " + status + ") texto sensível omitido");
                Refuses(() => store.RefreshCatalog(bundled, unavailable,
                    () => new Result(1, new Output(), error)), "HTTP " + status);
            }
            Refuses(() => store.RefreshCatalog(bundled, unavailable, () => Response(1)), "autenticação ou rede");
            Refuses(() => store.RefreshCatalog(bundled, unavailable, () => Response(0, new string('x', 17000))), "excessiva");
            Refuses(() => store.RefreshCatalog(bundled, unavailable, () => Response(0, "{}")), "Esquema");
            store.Write("manifest.json", json.Replace("\"revision\": 6", "\"revision\": 3").Replace("refs/pull/82/head", "refs/pull/50/head").Replace(bundled.Candidate.Sha, "6771b21e0e815d40d93b84696d3f6fb424cfbd46"));
            Assert(store.GetCatalog().SameVersions(bundled), "catálogo anterior não oculta a candidata de memória");
            string newer = json.Replace("\"revision\": 6", "\"revision\": 7");
            foreach (var changed in new[] { newer.Replace("refs/pull/82/head", "refs/pull/59/head"), newer.Replace(bundled.Candidate.Sha, GodotAdapter.Previous.Sha) })
            {
                Refuses(() => store.RefreshCatalog(bundled, () => changed, null), "incompatível");
                store.Write("manifest.json", changed);
                Assert(store.GetCatalog().SameVersions(bundled), "cache divergente recusado");
            }
            var cached = store.RefreshCatalog(bundled, unavailable, () => Response(0, newer));
            Assert(cached.Revision == 7 && store.GetCatalog().Revision == 7, "catálogo autenticado válido em cache");
            Refuses(() => store.RefreshCatalog(cached, () => json, null), "obsoleto");
            Assert(store.GetCatalog().Revision == 7, "cache preservado após recusar rollback");
            var report = new OwnerReport(new TestSession("minilife", bundled.Sandbox.Sha, "4.7.2.stable.fixture", 1,
                false, Response(0)), 2, "");
            Assert(report.Destination.EndsWith("/pull/24") && report.Endpoint.EndsWith("/issues/24/comments")
                && report.Text.Contains("MiniLife AI"), "destino e alvo MiniLife");
            var sender = new ReportDelivery(store, (args, input) =>
            {
                if (args[0] == "api") Assert(args.Last() == report.Endpoint, "endpoint MiniLife fixo");
                return Response(0, args.Contains("POST") ? report.Destination + "#issuecomment-31" : "");
            });
            Refuses(() => sender.Send(report, "https://github.com/" + OwnerReport.Repository + "/issues/10", true), "destino");
            Assert(sender.Send(report, report.Destination, true).EndsWith("#issuecomment-31"), "recibo MiniLife");
        }

        static int Child(string[] args)
        {
            if (args[0] == "--echo-args")
            {
                Console.WriteLine(new JavaScriptSerializer().Serialize(args.Skip(1).ToArray()));
                return 0;
            }
            if (args[0] == "--version") { Console.WriteLine("4.7.2.stable.fixture"); return 0; }
            string project = args[Array.IndexOf(args, "--path") + 1];
            if (project != Directory.GetCurrentDirectory() || !File.Exists(Path.Combine(project, "project.godot"))) return 21;
            string data = Environment.GetEnvironmentVariable("APPDATA");
            string cache = Environment.GetEnvironmentVariable("LOCALAPPDATA");
            if (!data.Contains("\\MiniMundos fixtures ") || !cache.Contains("\\MiniMundos fixtures ")) return 22;
            if (args.Contains("--import"))
            {
                Directory.CreateDirectory(Path.Combine(project, ".godot"));
                File.AppendAllText(Path.Combine(cache, "imports"), "I");
            }
            else File.AppendAllText(Path.Combine(data, "save.txt"), "S");
            return 0;
        }

        static void Assert(bool condition, string name)
        {
            if (!condition) throw new Exception("Falhou: " + name);
            Console.WriteLine("OK " + name);
        }

        static void Refuses(Action action, string fragment)
        {
            try { action(); }
            catch (LauncherError error) { Assert(error.Message.Contains(fragment), fragment); return; }
            throw new Exception("Falha esperada: " + fragment);
        }

        static string Git(string git, string folder, params string[] args)
        {
            var result = Native.Run(git, folder, new[] { "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                "-c", "commit.gpgsign=false", "-c", "core.autocrlf=false" }.Concat(args), 20, null);
            if (result.Code != 0) throw new Exception("Git fixture: " + result.Err.Text);
            return result.Out.Text.ToString().Trim();
        }

        static string CreateFixture(string git, string folder, string content)
        {
            Directory.CreateDirectory(Path.Combine(folder, "game"));
            Git(git, folder, "init", "--quiet", "--template=");
            File.WriteAllText(Path.Combine(folder, "game", "project.godot"), content);
            Git(git, folder, "add", "game/project.godot");
            Git(git, folder, "commit", "--quiet", "-m", "Fixture " + content);
            return Git(git, folder, "rev-parse", "HEAD");
        }

        static void Run()
        {
            var store = new Store(Root);
            string longRoot = Path.Combine(Root, "long-path");
            string longFolder = Path.Combine(longRoot, new string('a', 120), new string('b', 120));
            Directory.CreateDirectory(Store.ExtendedPath(longFolder));
            File.WriteAllText(Store.ExtendedPath(Path.Combine(longFolder, "fixture.txt")), "fixture");
            Store.DeleteTemporaryTree(longRoot);
            Assert(!Directory.Exists(longRoot), "limpeza de cache com caminho acima de 260 caracteres");
            Catalog catalog = store.GetCatalog();
            Assert(Catalog.ValidSha(catalog.Approved.Sha) && Catalog.ValidSha(catalog.Candidate.Sha), "manifesto embutido");
            string json;
            using (var reader = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("LauncherManifest")))
                json = reader.ReadToEnd();
            Refuses(() => Catalog.Parse(json.Replace(catalog.Approved.Sha, "not-a-sha")), "SHA inválido");
            Refuses(() => Catalog.Parse(json.Replace("refs/pull/82/head", "refs/heads/qualquer")), "referência");
            Refuses(() => Catalog.Parse(json.Replace("\"schema\": 2", "\"schema\": 3")), "Esquema do manifesto inválido.");
            Refuses(() => Catalog.Parse(json.Replace("\"revision\": 6", "\"revision\": 6, \"url\": \"file:///teste\"")), "Esquema");
            store.Write("manifest.json", json.Replace("\"revision\": 6", "\"revision\": 7"));
            Assert(store.GetCatalog().Revision == 7, "usuário lê o catálogo validado sem reinstalar");

            string[] values = { "", "pasta com espaços", @"C:\Pasta com espaços\", "com \"aspas\"", "\\\" literal", "a & b | c" };
            var probe = Native.Run(Self, Root, new[] { "--echo-args" }.Concat(values), 15, null);
            Assert(probe.Code == 0 && new JavaScriptSerializer().Deserialize<string[]>(probe.Out.Text.ToString()).SequenceEqual(values),
                "argumentos Windows vazios, espaços, aspas, barras e metacaracteres");

            using (store.Lock())
            {
                bool locked = false;
                try { using (store.Lock()) { } }
                catch (IOException) { locked = true; }
                Assert(locked, "bloqueio de segunda instância");
            }

            var game = new GameProfile("Fixture", "minimundos", "https://127.0.0.1:1/fixture.git", "game", new GodotAdapter());
            string git = Native.Find(null, "git.exe");
            Assert(git != null, "Git detectado no Windows");
            string path = Environment.GetEnvironmentVariable("PATH");
            Environment.SetEnvironmentVariable("PATH", "");
            Refuses(() => store.Play(game, catalog.Approved, false, _ => { }), "Git ausente");
            Refuses(() => game.Adapter.Play(store, game, catalog.Approved, Root, _ => { }, RunMode.HeadlessSmoke, null), "Godot ausente");
            Environment.SetEnvironmentVariable("PATH", path);
            store.Write("godot.txt", Self);

            string development = store.Folder("development");
            string sha1 = CreateFixture(git, development, "aprovada");
            string staging = store.Folder("candidate");
            string sha2 = CreateFixture(git, staging, "candidata");
            string versions = store.Folder("versions", game.Id);
            string checkout1 = Path.Combine(versions, sha1);
            string checkout2 = Path.Combine(versions, sha2);
            Git(git, versions, "clone", "--quiet", development, checkout1);
            Git(git, versions, "clone", "--quiet", staging, checkout2);
            string devProject = Path.Combine(development, "game", "project.godot");
            File.AppendAllText(devProject, "- alteração local");
            File.WriteAllText(Path.Combine(development, "save.txt"), "original");
            var v1 = new Version("Fixture 1", "refs/heads/main", sha1);
            var v2 = new Version("Fixture 2", "refs/pull/11/head", sha2);

            Assert(store.Play(game, v1, false, _ => { }, RunMode.HeadlessSmoke) == sha1, "execução aprovada com Godot simulado");
            Assert(store.Play(game, v2, false, _ => { }, RunMode.HeadlessSmoke) == sha2, "execução candidata com Godot simulado");
            var unavailable = new Version("Indisponível", "refs/pull/12/head", new string('a', 40));
            Refuses(() => store.Play(game, unavailable, false, _ => { }, RunMode.HeadlessSmoke), "download do GitHub");
            Assert(store.History(game).SequenceEqual(new[] { sha2, sha1 }) &&
                !Directory.EnumerateDirectories(versions, "pending-*").Any(), "falha de rede preserva o histórico e o cache");
            Assert(store.Play(game, null, true, _ => { }, RunMode.HeadlessSmoke) == sha1, "rollback offline para o último SHA funcional");
            Assert(File.ReadAllText(Path.Combine(store.Folder("cache", game.Id, sha1), "imports")) == "I",
                "reutilização dos recursos importados no rollback");
            Assert(File.ReadAllText(Path.Combine(store.Folder("saves", game.Id, sha1), "save.txt")) == "SS" &&
                File.ReadAllText(Path.Combine(store.Folder("saves", game.Id, sha2), "save.txt")) == "S" &&
                File.ReadAllText(Path.Combine(development, "save.txt")) == "original" &&
                File.ReadAllText(devProject) == "aprovada- alteração local", "saves por SHA e trabalho original preservados");

            string changedCopy = Path.Combine(checkout2, "game", "project.godot");
            File.WriteAllText(changedCopy, "alteração na cópia de teste");
            Refuses(() => store.Play(game, v2, false, _ => { }, RunMode.HeadlessSmoke), "alterações locais");
            Assert(File.ReadAllText(changedCopy) == "alteração na cópia de teste", "alteração na cópia de teste preservada");
            string wrong = Path.Combine(versions, unavailable.Sha);
            Git(git, versions, "clone", "--quiet", staging, wrong);
            Refuses(() => store.Play(game, unavailable, false, _ => { }, RunMode.HeadlessSmoke), "SHA diferente");
        }
    }
}

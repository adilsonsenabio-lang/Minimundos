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
            if (args.Length > 0) return Child(args);
            string originalPath = Environment.GetEnvironmentVariable("PATH");
            try
            {
                Run();
                return 0;
            }
            catch (Exception error) { Console.Error.WriteLine(error); return 1; }
            finally
            {
                Environment.SetEnvironmentVariable("PATH", originalPath);
                Store.DeleteTemporaryTree(Root);
            }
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
            Refuses(() => Catalog.Parse(json.Replace("refs/pull/11/head", "refs/heads/qualquer")), "referência");
            Refuses(() => Catalog.Parse(json.Replace("\"schema\": 1", "\"schema\": 3")), "esquema");
            Refuses(() => Catalog.Parse(json.Replace("\"revision\": 1", "\"revision\": 1, \"url\": \"file:///teste\"")), "Esquema");
            store.Write("manifest.json", json.Replace("\"revision\": 1", "\"revision\": 2"));
            Assert(store.GetCatalog().Revision == 2, "usuário lê o catálogo validado sem reinstalar");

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
            Refuses(() => game.Adapter.Play(store, game, catalog.Approved, Root, _ => { }, RunMode.HeadlessSmoke), "Godot ausente");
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

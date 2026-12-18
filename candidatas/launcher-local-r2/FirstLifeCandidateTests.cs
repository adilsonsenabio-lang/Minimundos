using System;
using System.IO;
using System.IO.Compression;
using System.Linq;

namespace MiniMundos.Launcher
{
    static class FirstLifeCandidateTests
    {
        static int passed;
        static void Check(string title, Action test)
        {
            test(); Console.WriteLine("PASS " + title); passed++;
        }
        static void Equal(bool value) { if (!value) throw new Exception("Unexpected test result"); }
        static void Reject(Action test)
        {
            try { test(); }
            catch (LauncherError) { return; }
            throw new Exception("Invalid input accepted");
        }
        static void Put(string path, string name)
        {
            using (var zip = ZipFile.Open(path, ZipArchiveMode.Update))
            using (var writer = new StreamWriter(zip.CreateEntry(name).Open()))
                writer.Write("fixture");
        }
        static int Main(string[] args)
        {
            const string Good = "https://github.com/adilsonsenabio-lang/Minimundos/releases/download/teste/Candidata.zip";
            string hash = new string('f', 64);
            string entry = "candidata/JOGAR-Ilha-Viva.cmd";
            string json = "{\"schema\":1,\"candidates\":[{\"id\":\"first-life\",\"title\":\"First Life\",\"zip_url\":\"" +
                Good + "\",\"sha256\":\"" + hash + "\",\"launcher\":\"" + entry + "\"}]}";
            string root = Path.Combine(Path.GetTempPath(), "fl-test-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(root);
            string outDir = Path.Combine(root, "out"); Directory.CreateDirectory(outDir);
            try
            {
                Check("catalogo", () => Equal(FirstLifeCandidate.Parse(json).Single().Id == "first-life"));
                Check("outro repositorio", () => Reject(() => FirstLifeCandidate.Parse(json.Replace("/Minimundos/", "/Outro/"))));
                Check("url userinfo", () => Reject(() => FirstLifeCandidate.ReleaseUrl(Good.Replace("github.com", "github.com@evil.invalid"))));
                Check("adulteracao de host", () => Reject(() => FirstLifeCandidate.ReleaseUrl(Good.Replace("github.com", "github.com.evil.invalid"))));
                Check("desvio de caminho", () => Reject(() => FirstLifeCandidate.ReleaseUrl(Good.Replace("teste/", "teste/%2E%2E/"))));
                Check("anexo nao zip", () => Reject(() => FirstLifeCandidate.ReleaseUrl(Good + ".exe")));
                Check("sha invalido", () => Reject(() => FirstLifeCandidate.Parse(json.Replace(hash, "abc"))));
                Check("launcher arbitrario", () => Reject(() => FirstLifeCandidate.Parse(json.Replace(entry, "candidata/arquivo.cmd"))));
                Check("windows reserved", () => Reject(() => FirstLifeCandidate.Relative("dir/CON.txt")));
                Check("windows alternate stream", () => Reject(() => FirstLifeCandidate.Relative("dir/file.txt:alternate")));
                Check("zip traversal", () =>
                {
                    string zip = Path.Combine(root, "traversal.zip"); Put(zip, "../danger.txt");
                    Reject(() => FirstLifeCandidate.Extract(zip, outDir, FirstLifeCandidate.Relative(entry)));
                    Equal(!File.Exists(Path.Combine(root, "danger.txt")));
                });
                Check("zip path duplicate", () =>
                {
                    string zip = Path.Combine(root, "duplicate.zip"); Put(zip, "file.txt"); Put(zip, "FILE.TXT");
                    Reject(() => FirstLifeCandidate.Extract(zip, outDir, FirstLifeCandidate.Relative(entry)));
                });
                Check("zip sem launcher", () =>
                {
                    string zip = Path.Combine(root, "missing.zip"); Put(zip, "other.txt");
                    Reject(() => FirstLifeCandidate.Extract(zip, outDir, FirstLifeCandidate.Relative(entry)));
                });
                Check("data e grupo opcionais no catalogo 1", () =>
                {
                    var item = FirstLifeCandidate.Parse(json).Single();
                    Equal(item.Group == "recent" && !item.ModifiedAt.HasValue && item.DisplayDate() == "Sem data");
                });
                Check("recentes por data e historico separado", () =>
                {
                    string old = FirstLifeCandidate.Parse(json).Single().Id;
                    string recent1 = json.Replace("first-life", "first-life-old")
                        .Replace("\"launcher\":", "\"group\":\"recent\",\"modified_at\":\"2026-12-17T15:23:32-03:00\",\"launcher\":");
                    string recent2 = json.Replace("first-life", "first-life-new")
                        .Replace("\"launcher\":", "\"group\":\"recent\",\"modified_at\":\"2026-12-17T19:34:27Z\",\"launcher\":");
                    string history = json.Replace("first-life", "first-life-history")
                        .Replace("\"launcher\":", "\"group\":\"history\",\"modified_at\":\"2026-12-16T13:34:27-03:00\",\"launcher\":");
                    var parsed = FirstLifeCandidate.Parse(recent1).Concat(FirstLifeCandidate.Parse(history))
                        .Concat(FirstLifeCandidate.Parse(json)).Concat(FirstLifeCandidate.Parse(recent2));
                    Equal(String.Join(",", FirstLifeCandidate.OrderedGroup(parsed, false).Select(c => c.Id)) ==
                        "first-life-new,first-life-old," + old);
                    Equal(FirstLifeCandidate.OrderedGroup(parsed, true).Single().Id == "first-life-history");
                    Equal(FirstLifeCandidate.OrderedGroup(parsed, false).First().DisplayDate().StartsWith("17/12/2026 "));
                });
                Check("rejeita data sem fuso e grupo desconhecido", () =>
                {
                    Reject(() => FirstLifeCandidate.Parse(json.Replace("\"launcher\":", "\"modified_at\":\"2026-12-17T16:34:27\",\"launcher\":")));
                    Reject(() => FirstLifeCandidate.Parse(json.Replace("\"launcher\":", "\"group\":\"lixeira\",\"launcher\":")));
                });
                Check("normaliza caminhos antigos sem permitir traversal", () =>
                {
                    string zip = Path.Combine(root, "backslash.zip"); Put(zip, "..\\danger-win.txt");
                    Reject(() => FirstLifeCandidate.Extract(zip, outDir, FirstLifeCandidate.Relative(entry)));
                    Equal(!File.Exists(Path.Combine(root, "danger-win.txt")));
                });
                if (args.Length == 3)
                {
                    Check("SHA real", () => FirstLifeCandidate.CheckHash(args[0], args[1].ToLowerInvariant()));
                    Check("SHA rejeita adulteracao", () => Reject(() => FirstLifeCandidate.CheckHash(args[0], hash)));
                    Check("extrai ZIP real sem executar", () =>
                    {
                        string path = Path.Combine(root, "real"); Directory.CreateDirectory(path);
                        string expected = FirstLifeCandidate.Relative(args[2]);
                        FirstLifeCandidate.Extract(args[0], path, expected);
                        Equal(File.Exists(Path.Combine(path, expected)));
                    });
                }
                Console.WriteLine("TOTAL " + passed);
                return 0;
            }
            finally { if (Directory.Exists(root)) Store.DeleteTemporaryTree(root); }
        }
    }
}

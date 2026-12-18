using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace MiniMundos.Launcher
{
    sealed class TestSession
    {
        public readonly string Id = Guid.NewGuid().ToString("N");
        public readonly string Game, Sha, Engine;
        public readonly long Seconds;
        public readonly bool Imported, Complete;
        public readonly int Code, Errors, Warnings;

        public TestSession(string game, string sha, string engine, long seconds, bool imported, Result result)
        {
            if ((game != "minimundos" && game != "minilife") || !Catalog.ValidSha(sha) || !Regex.IsMatch(engine ?? "", @"\A4\.\d+(?:\.\d+)?\.[A-Za-z0-9.]{1,64}\z"))
                throw new LauncherError("Metadados inválidos para o relatório.");
            Game = game; Sha = sha; Engine = engine; Seconds = seconds; Imported = imported;
            Code = result.Code; Errors = result.Out.Errors + result.Err.Errors;
            Warnings = result.Out.Warnings + result.Err.Warnings;
            Complete = !result.Out.Incomplete && !result.Err.Incomplete;
        }

        public string Summary()
        {
            return string.Format(CultureInfo.InvariantCulture,
                "Alvo: {6}\nSHA: {0}\nGodot: {1}\nDuração: {2} s\nCódigo de saída: {3}\nDiagnósticos: {4}\nImportação: {5}",
                Sha, Engine, Seconds, Code, Complete
                    ? string.Format(CultureInfo.InvariantCulture, "{0} erro(s), {1} aviso(s)", Errors, Warnings)
                    : "captura incompleta",
                Imported ? "executada nesta sessão" : "cache reutilizado", Game == "minilife" ? "MiniLife AI" : "MiniMundos");
        }
    }

    sealed class OwnerReport
    {
        public const string Repository = "adilsonsenabio-lang/Minimundos";
        const string CandidateSha = "a6743ac61a07918456faa19de7632a2da4fa97c0";
        public static readonly string[] Outcomes = { "Funcionou", "Encontrei problema", "Teste parcial" };
        const string SandboxSha = "851a71da164dadca5222a61f8c05870c480614a6";
        public readonly string Text, Id, Destination, Endpoint;

        public OwnerReport(TestSession session, int outcome, string observation)
        {
            if (outcome < 0 || outcome >= Outcomes.Length) throw new LauncherError("Selecione sua avaliação.");
            string note = (observation ?? "").Trim();
            if (!Regex.IsMatch(note, @"\A[\p{L}0-9 .,;!?()\r\n-]{0,240}\z") ||
                Regex.IsMatch(note, @"[a-z0-9]{24,}", RegexOptions.IgnoreCase))
                throw new LauncherError("Use até 240 caracteres de texto simples, sem caminhos, links, e-mails ou identificadores.");
            Id = session.Id;
            bool sandbox = session.Game == "minilife" && session.Sha == SandboxSha;
            bool island = session.Game == "minimundos" && session.Sha == CandidateSha;
            if (sandbox || island)
            {
                Destination = "https://github.com/" + Repository + (sandbox ? "/pull/24" : "/issues/10");
                Endpoint = "repos/" + Repository + (sandbox ? "/issues/24/comments" : "/issues/10/comments");
            }
            Text = "[OWNER_TEST]\nRepo: " + Repository + "\n" + Marker + "\n" + session.Summary() +
                "\nAvaliação do proprietário: " + Outcomes[outcome] +
                (note.Length == 0 ? "" : "\nObservação: " + Regex.Replace(note, @"\s+", " ")) +
                (sandbox ? "\nPR #24" : island ? "\nIssue #10 · PR #11" : "\nDestino: somente local");
        }

        public string Marker { get { return "ID de teste: " + Id; } }
    }

    sealed class ReportDelivery
    {
        readonly Store store;
        readonly Func<string[], string, Result> gh;

        public ReportDelivery(Store store, Func<string[], string, Result> gh)
        {
            this.store = store;
            this.gh = gh;
        }

        public static ReportDelivery ForGitHub(Store store)
        {
            string executable = Native.Find(null, "gh.exe");
            if (executable == null) throw new LauncherError("GitHub CLI indisponível. Use a cópia manual ou salve localmente.");
            return new ReportDelivery(store, (args, input) => Native.Run(executable, store.Root, args, 25,
                new Dictionary<string, string> { { "GH_PROMPT_DISABLED", "1" }, { "GH_NO_UPDATE_NOTIFIER", "1" } },
                input: input));
        }

        public static string Save(Store store, OwnerReport report)
        {
            string directory = store.Folder("reports");
            string file = Path.Combine(directory, report.Id + ".txt");
            store.Write(file, report.Text);
            return file;
        }

        public string Send(OwnerReport report, string confirmedDestination, bool consent)
        {
            string expected = report.Destination;
            if (!consent || expected == null || confirmedDestination != expected)
                throw new LauncherError("Envio exige confirmação do destino autorizado.");
            string receiptFile = Path.Combine(store.Folder("reports"), report.Id + ".receipt");
            string local = store.Read(receiptFile);
            if (ValidReceipt(local, expected)) return local;
            Save(store, report);

            Run(new[] { "auth", "status", "--hostname", "github.com" }, null,
                "Autenticação gh indisponível. Use a cópia manual ou salve localmente.");
            string endpoint = report.Endpoint;
            string lookup = ".[] | select(.body | split(\"\\n\") | index(\"" + report.Marker + "\")) | .html_url";
            string existing = Run(new[] { "api", "--hostname", "github.com", "--paginate", "--jq", lookup, endpoint },
                null, "Não foi possível conferir duplicatas no GitHub. Tente novamente ou verifique o ID manualmente.");
            string receipt = null;
            foreach (string url in existing.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
                if (ValidReceipt(url, expected)) { receipt = url; break; }
            if (receipt == null && existing.Length != 0)
                throw new LauncherError("Resposta inesperada ao conferir duplicatas. Confira o ID manualmente.");
            if (receipt == null)
            {
                string payload = new JavaScriptSerializer().Serialize(new { body = report.Text });
                // ASCII JSON keeps non-ASCII text independent of the native stdin code page.
                payload = Regex.Replace(payload, @"[^\x00-\x7F]",
                    match => "\\u" + ((int)match.Value[0]).ToString("x4", CultureInfo.InvariantCulture));
                receipt = Run(new[] { "api", "--hostname", "github.com", "--method", "POST",
                    "--input", "-", "--jq", ".html_url", endpoint }, payload,
                    "Envio não confirmado. Tente novamente para verificar o ID no GitHub antes de reenviar.");
                if (!ValidReceipt(receipt, expected))
                    throw new LauncherError("GitHub não retornou uma URL de comentário válida. Confira antes de reenviar.");
            }
            try { store.Write(receiptFile, receipt); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return receipt;
        }

        static bool ValidReceipt(string url, string destination)
        {
            return Regex.IsMatch(url ?? "", @"\A" + Regex.Escape(destination) + @"#issuecomment-[1-9][0-9]*\z");
        }

        string Run(string[] args, string input, string failure)
        {
            Result result;
            try { result = gh(args, input); }
            catch (LauncherError) { throw new LauncherError(failure); }
            catch (IOException) { throw new LauncherError(failure); }
            catch (System.ComponentModel.Win32Exception) { throw new LauncherError(failure); }
            if (result.Code != 0 || result.Out.Incomplete || result.Err.Incomplete ||
                result.Out.Text.Length >= 16000) throw new LauncherError(failure);
            return result.Out.Text.ToString().Trim();
        }
    }
}

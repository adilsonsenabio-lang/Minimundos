using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.Linq;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace MiniMundos.Launcher
{
    sealed class FirstLifeCandidate
    {
        const string Repo = "/adilsonsenabio-lang/Minimundos/releases/download/";
        const string CatalogUrl = "https://raw.githubusercontent.com/adilsonsenabio-lang/Minimundos/refs/heads/pingo/first-life-candidatas/candidatas/catalogo.json";
        const long Cap = 512L * 1024 * 1024;
        internal readonly string Id, Title, Hash, Entry, Group;
        internal readonly DateTimeOffset? ModifiedAt;
        internal readonly Uri Url;
        internal readonly string LocalFilename;
        internal bool IsLocal { get { return LocalFilename != null; } }
        static readonly Regex Token = new Regex(@"\A[a-zA-Z0-9][a-zA-Z0-9_.-]{0,127}\z", RegexOptions.CultureInvariant);
        static readonly Regex ZipName = new Regex(@"\A[a-zA-Z0-9][a-zA-Z0-9_.-]{0,120}\.zip\z", RegexOptions.IgnoreCase);
        static readonly Regex EntryName = new Regex(@"\AJOGAR-[a-zA-Z0-9][a-zA-Z0-9_-]{0,80}\.cmd\z", RegexOptions.IgnoreCase);
        static readonly Regex Device = new Regex(@"\A(?:CON|PRN|AUX|NUL|COM[0-9¹²³]|LPT[0-9¹²³])(?:\.|\z)", RegexOptions.IgnoreCase);
        static LauncherError Invalid() { return new LauncherError("Catálogo ou pacote de candidata inválido."); }
        static string Required(Dictionary<string, object> entry, string key)
        {
            object value;
            if (!entry.TryGetValue(key, out value) || !(value is string)) throw Invalid();
            return (string)value;
        }
        internal static Uri ReleaseUrl(string value)
        {
            Uri uri;
            if (!Uri.TryCreate(value, UriKind.Absolute, out uri) || uri.Scheme != "https" ||
                uri.Host != "github.com" || !uri.IsDefaultPort || uri.UserInfo != "" ||
                uri.Query != "" || uri.Fragment != "" || !uri.AbsolutePath.StartsWith(Repo, StringComparison.Ordinal))
                throw Invalid();
            var segments = uri.AbsolutePath.Substring(Repo.Length).Split('/');
            if (segments.Length != 2 || !Token.IsMatch(segments[0]) || !ZipName.IsMatch(segments[1]) ||
                !String.Equals(value, "https://github.com" + uri.AbsolutePath, StringComparison.Ordinal)) throw Invalid();
            return uri;
        }
        internal static string Relative(string value)
        {
            if (String.IsNullOrEmpty(value) || value.Length > 210 || value.IndexOf('\\') >= 0) throw Invalid();
            foreach (var part in value.Split('/'))
            {
                if (part.Length == 0 || part == "." || part == ".." || part != part.Trim() ||
                    part.EndsWith(".", StringComparison.Ordinal) || Device.IsMatch(part) ||
                    part.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
                    throw Invalid();
            }
            return value.Replace('/', Path.DirectorySeparatorChar);
        }
        FirstLifeCandidate(Dictionary<string, object> value, bool local)
        {
            Id = Required(value, "id");
            Title = Required(value, "title");
            Hash = Required(value, "sha256").ToLowerInvariant();
            if (local)
            {
                LocalFilename = Required(value, "filename");
                if (!ZipName.IsMatch(LocalFilename) || !Id.StartsWith("local-", StringComparison.Ordinal))
                    throw Invalid();
            }
            else
            {
                if (Id.StartsWith("local-", StringComparison.Ordinal)) throw Invalid();
                Url = ReleaseUrl(Required(value, "zip_url"));
            }
            Entry = Relative(Required(value, "launcher"));
            object groupValue, dateValue;
            Group = "recent";
            if (value.TryGetValue("group", out groupValue))
            {
                Group = groupValue as string;
                if (Group != "recent" && Group != "history") throw Invalid();
            }
            if (value.TryGetValue("modified_at", out dateValue))
            {
                var rawDate = dateValue as string;
                DateTimeOffset stamp;
                if (rawDate == null || !Regex.IsMatch(rawDate, @"\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,7})?(?:Z|[+-]\d{2}:\d{2})\z") ||
                    !DateTimeOffset.TryParse(rawDate, CultureInfo.InvariantCulture, DateTimeStyles.None, out stamp)) throw Invalid();
                ModifiedAt = stamp;
            }
            if (!Token.IsMatch(Id) || Title.Length == 0 || Title.Length > 130 ||
                Regex.IsMatch(Title, @"[\p{Cc}\p{Cf}]") ||
                !Regex.IsMatch(Hash, @"\A[0-9a-f]{64}\z") ||
                !EntryName.IsMatch(Path.GetFileName(Entry))) throw Invalid();
        }
        public override string ToString() { return Title; }
        internal string DisplayDate()
        {
            return ModifiedAt.HasValue ? ModifiedAt.Value.ToLocalTime().ToString("dd/MM/yyyy HH:mm", CultureInfo.GetCultureInfo("pt-BR"))
                : "Sem data";
        }
        internal static IEnumerable<FirstLifeCandidate> OrderedGroup(IEnumerable<FirstLifeCandidate> items, bool history)
        {
            return items.Where(x => (x.Group == "history") == history)
                .OrderByDescending(x => x.ModifiedAt ?? DateTimeOffset.MinValue);
        }
        internal static FirstLifeCandidate[] Parse(string json, bool local = false)
        {
            if (Encoding.UTF8.GetByteCount(json) > 65536) throw Invalid();
            var ser = new JavaScriptSerializer { MaxJsonLength = 65536, RecursionLimit = 8 };
            var obj = ser.DeserializeObject(json) as Dictionary<string, object>;
            object a, b;
            if (obj == null || !obj.TryGetValue("schema", out a) || !(a is int) || (int)a != 1 ||
                !obj.TryGetValue("candidates", out b) || !(b is object[]) || ((object[])b).Length > 40) throw Invalid();
            var result = new List<FirstLifeCandidate>();
            var ids = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var raw in (object[])b)
            {
                var entry = raw as Dictionary<string, object>;
                if (entry == null) throw Invalid();
                var parsed = new FirstLifeCandidate(entry, local);
                if (!ids.Add(parsed.Id)) throw Invalid();
                result.Add(parsed);
            }
            return result.ToArray();
        }
        internal static FirstLifeCandidate[] LocalCatalog()
        {
            var assembly = typeof(FirstLifeCandidate).Assembly;
            using (var stream = assembly.GetManifestResourceStream("FirstLifeLocalCatalog"))
            {
                if (stream == null) return new FirstLifeCandidate[0];
                using (var reader = new StreamReader(stream, new UTF8Encoding(false, true)))
                    return Parse(reader.ReadToEnd(), true);
            }
        }

        internal static FirstLifeCandidate[] Catalog()
        {
            using (var stream = new MemoryStream())
            {
                Download(new Uri(CatalogUrl + "?refresh=" + DateTime.UtcNow.Ticks.ToString(CultureInfo.InvariantCulture)), stream, 65536, false);
                return Parse(new UTF8Encoding(false, true).GetString(stream.ToArray()));
            }
        }
        static void Download(Uri uri, Stream output, long cap, bool release)
        {
            for (int redirects = 0; redirects <= 3; redirects++)
            {
                var req = (HttpWebRequest)WebRequest.Create(uri);
                req.AllowAutoRedirect = false;
                req.Timeout = req.ReadWriteTimeout = 15000;
                req.UserAgent = "MiniMundos-Launcher";
                using (var res = (HttpWebResponse)req.GetResponse())
                {
                    int status = (int)res.StatusCode;
                    if (status >= 300 && status < 400)
                    {
                        Uri next;
                        if (!release || !Uri.TryCreate(res.Headers["Location"], UriKind.Absolute, out next) ||
                            next.Scheme != "https" || !next.IsDefaultPort || next.UserInfo != "" ||
                            next.Fragment != "" ||
                            (next.Host != "release-assets.githubusercontent.com" && next.Host != "objects.githubusercontent.com")) throw Invalid();
                        uri = next;
                        continue;
                    }
                    if (status != 200 || res.ContentLength > cap) throw Invalid();
                    using (var input = res.GetResponseStream()) Copy(input, output, cap);
                    return;
                }
            }
            throw Invalid();
        }
        static void Copy(Stream input, Stream output, long limit)
        {
            var buffer = new byte[65536];
            int read;
            long sum = 0;
            while ((read = input.Read(buffer, 0, buffer.Length)) != 0)
            {
                sum += read;
                if (sum > limit) throw Invalid();
                output.Write(buffer, 0, read);
            }
        }
        internal static void CheckHash(string path, string hash)
        {
            using (var sha = SHA256.Create())
            using (var stream = File.OpenRead(path))
            {
                if (stream.Length > Cap) throw Invalid();
                string actual = BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
                if (actual != hash) throw new LauncherError("SHA-256 da candidata não confere. Nenhum jogo foi aberto.");
            }
        }
        internal static void Extract(string zip, string root, string entryPath)
        {
            bool present = false;
            long count = 0, size = 0;
            var paths = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            using (var archive = ZipFile.OpenRead(zip))
            {
                foreach (var entry in archive.Entries)
                {
                    // Older Windows ZIP tools stored backslashes. Normalize before all path checks.
                    string name = entry.FullName.Replace((char)92, '/');
                    bool directory = name.EndsWith("/", StringComparison.Ordinal);
                    string relative = Relative(directory ? name.Substring(0, name.Length - 1) : name);
                    if (++count > 16000 || !paths.Add(relative) ||
                        ((entry.ExternalAttributes >> 16) & 0xF000) == 0xA000 ||
                        (entry.ExternalAttributes & 0x400) != 0 || entry.Length > 512L * 1024 * 1024)
                        throw Invalid();
                    size += entry.Length;
                    if (size > 1024L * 1024 * 1024) throw Invalid();
                    string path = Path.Combine(root, relative);
                    ProjectPaths.RequirePlainPath(root, path);
                    if (directory)
                    {
                        if (entry.Length != 0) throw Invalid();
                        Directory.CreateDirectory(path);
                        continue;
                    }
                    Directory.CreateDirectory(Path.GetDirectoryName(path));
                    using (var source = entry.Open())
                    using (var output = new FileStream(path, FileMode.CreateNew))
                    {
                        Copy(source, output, entry.Length);
                        if (output.Length != entry.Length) throw Invalid();
                    }
                    if (String.Equals(relative, entryPath, StringComparison.OrdinalIgnoreCase)) present = true;
                }
            }
            if (!present) throw new LauncherError("O pacote não contém o arquivo de abertura indicado.");
        }
        internal string GetArchive(Store store)
        {
            if (IsLocal)
            {
                string parent = AppDomain.CurrentDomain.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
                string localPath = Path.Combine(parent, "biblioteca-local", LocalFilename);
                ProjectPaths.RequirePlainPath(parent, localPath);
                if (!File.Exists(localPath))
                    throw new LauncherError("O pacote local desta versão não está instalado.");
                CheckHash(localPath, Hash);
                return localPath;
            }
            string work = store.Folder("first-life-candidatas", Hash);
            string archive = Path.Combine(work, "pacote.zip");
            ProjectPaths.RequirePlainPath(store.Root, archive);
            if (!File.Exists(archive))
            {
                string part = Path.Combine(work, Guid.NewGuid().ToString("N") + ".partial");
                try
                {
                    using (var stream = new FileStream(part, FileMode.CreateNew)) Download(Url, stream, Cap, true);
                    CheckHash(part, Hash);
                    File.Move(part, archive);
                }
                finally { if (File.Exists(part)) File.Delete(part); }
            }
            CheckHash(archive, Hash);
            return archive;
        }
        internal string PrepareRun(Store store, string archive)
        {
            // Keep the unpacked path short enough for Windows, CMD and Godot.
            // Archives and environment profiles stay SHA-scoped, and every run is its own copy.
            string run = store.Folder("fl-runs", "r-" + Guid.NewGuid().ToString("N").Substring(0, 12));
            Extract(archive, run, Entry);
            return Path.Combine(run, Entry);
        }
        internal int Play(Store store, bool headlessSmoke = false)
        {
            string script = PrepareRun(store, GetArchive(store));
            try
            {
                if (script.IndexOfAny(new[] { '"', '%', '!' }) >= 0) throw Invalid();
                string windows = Environment.GetFolderPath(Environment.SpecialFolder.System);
                var start = new ProcessStartInfo(Path.Combine(windows, "cmd.exe"),
                    "/d /v:off /s /c \"\"" + script + "\"" + (headlessSmoke ? " -QA smoke -Headless" : "") + "\"") {
                    UseShellExecute = false,
                    CreateNoWindow = headlessSmoke,
                    WorkingDirectory = Path.GetDirectoryName(script)
                };
                start.EnvironmentVariables["APPDATA"] = store.Folder("first-life-candidatas", Hash, "roaming");
                start.EnvironmentVariables["LOCALAPPDATA"] = store.Folder("first-life-candidatas", Hash, "local");
                foreach (string name in new[] { "GROQ_API_KEY", "OPENAI_API_KEY", "MINIMUNDOS_LAUNCHER_ROOT",
                    "MINIMUNDOS_LAUNCHER_SHA", "MINIMUNDOS_ILHA_VIVA_SIMULAR", "MINIMUNDOS_ILHA_VIVA_GODOT",
                    "MINIMUNDOS_FIRST_LIFE_TEST_ROOT", "MM_V11_OLLAMA", "MINILIFE_REFLECTION_GATEWAY",
                    "MINILIFE_BRIDGE_URL", "MINILIFE_BRIDGE_TICKET", "MINILIFE_LIVE_MODE",
                    "MM_HYBRID_CONTEXT_TRIAL", "MM_COOP_LONG_10M", "MM_COOP_FOCUS_REAL" })
                    start.EnvironmentVariables.Remove(name);
                string scriptName = Path.GetFileName(script);
                if (String.Equals(scriptName, "JOGAR-Ilha-Viva.cmd", StringComparison.OrdinalIgnoreCase) &&
                    !File.Exists(Path.Combine(start.WorkingDirectory, "Godot_v4.7.2-stable_win64.exe")))
                {
                    string configured = store.Read("godot.txt");
                    if (!String.IsNullOrWhiteSpace(configured) && Path.IsPathRooted(configured) &&
                        String.Equals(Path.GetExtension(configured), ".exe", StringComparison.OrdinalIgnoreCase) &&
                        File.Exists(configured))
                        start.EnvironmentVariables["MINIMUNDOS_ILHA_VIVA_GODOT"] = configured;
                }
                using (var proc = Process.Start(start))
                {
                    proc.WaitForExit();
                    return proc.ExitCode;
                }
            }
            finally
            {
                // Candidate launchers can persist their own profiles inside their package.
                // Keep this candidate-only session separate; no daily save or file is touched.
            }
        }
    }

    sealed class FirstLifeCandidatesWindow : Form
    {
        readonly Store store;
        readonly ComboBox groups = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Top };
        readonly ListView versions = new ListView {
            View = View.Details, FullRowSelect = true, MultiSelect = false, HideSelection = false, Dock = DockStyle.Fill
        };
        readonly Button refresh = new Button { Text = "Buscar no GitHub", Dock = DockStyle.Left, Width = 152 };
        readonly Button play = new Button { Text = "Baixar e jogar", Dock = DockStyle.Right, Width = 152, Enabled = false };
        readonly Label status = new Label { Dock = DockStyle.Top, Height = 37, Padding = new Padding(4),
            Text = "Só abre um jogo quando tu clicar em Baixar e jogar." };
        FirstLifeCandidate[] entries = new FirstLifeCandidate[0];
        bool busy;
        internal FirstLifeCandidatesWindow(Store store)
        {
            this.store = store;
            Text = "MiniMundos | Candidatas First Life";
            StartPosition = FormStartPosition.CenterParent;
            ClientSize = new Size(745, 360);
            MinimumSize = new Size(680, 310);
            Padding = new Padding(12);
            Font = new Font("Segoe UI", 10);
            var header = new Panel { Dock = DockStyle.Top, Height = 42, Padding = new Padding(0, 0, 0, 9) };
            groups.AccessibleName = "Filtro de candidatas";
            groups.Items.AddRange(new object[] { "Recentes", "Histórico" });
            groups.SelectedIndex = 0;
            header.Controls.Add(groups);
            versions.AccessibleName = "Candidatas First Life";
            versions.Columns.Add("Nome da versão", 502);
            versions.Columns.Add("Modificado em (hora local)", 186);
            var footer = new Panel { Dock = DockStyle.Bottom, Height = 75 };
            var buttons = new Panel { Dock = DockStyle.Bottom, Height = 37 };
            buttons.Controls.Add(refresh); buttons.Controls.Add(play);
            footer.Controls.Add(buttons); footer.Controls.Add(status);
            Controls.Add(versions); Controls.Add(header); Controls.Add(footer);
            refresh.Click += async (s, e) => await RefreshList();
            versions.SelectedIndexChanged += (s, e) => UpdateButtons();
            groups.SelectedIndexChanged += (s, e) => { ShowGroup(); status.Text = GroupStatus(); };
            play.Click += async (s, e) =>
            {
                var item = versions.SelectedItems.Count == 1 ? versions.SelectedItems[0].Tag as FirstLifeCandidate : null;
                if (item == null) return;
                await Work("Conferindo SHA-256, preparando a cópia e abrindo o jogo...", async () =>
                {
                    int code = await Task.Run(() => item.Play(store));
                    return code == 0 ? "Sessão de teste encerrada. A versão diária não foi alterada."
                        : "A candidata retornou código " + code + ". A versão diária foi preservada.";
                });
            };
            FormClosing += (s, e) => { if (busy && e.CloseReason == CloseReason.UserClosing) e.Cancel = true; };
            Shown += (s, e) =>
            {
                entries = FirstLifeCandidate.LocalCatalog();
                ShowGroup();
                status.Text = entries.Length == 0 ? "Use Buscar no GitHub para carregar candidatas." : GroupStatus();
            };
        }
        internal void CheckInterface()
        {
            if (groups.SelectedIndex != 0 || groups.Items.Count != 2 || versions.Columns.Count != 2 || play.Enabled)
                throw new LauncherError("Estado inicial da lista de candidatas inválido.");
            groups.SelectedIndex = 1;
            if (versions.Items.Count != 0 || !status.Text.StartsWith("Nenhuma versão no histórico", StringComparison.Ordinal))
                throw new LauncherError("Filtro de histórico inválido.");
        }
        void ShowGroup()
        {
            versions.BeginUpdate();
            try
            {
                versions.Items.Clear();
                bool history = groups.SelectedIndex == 1;
                foreach (var candidate in FirstLifeCandidate.OrderedGroup(entries, history))
                {
                    var row = new ListViewItem(candidate.Title) { Tag = candidate };
                    row.SubItems.Add(candidate.DisplayDate());
                    versions.Items.Add(row);
                }
                if (versions.Items.Count != 0) versions.Items[0].Selected = true;
            }
            finally { versions.EndUpdate(); UpdateButtons(); }
        }
        string GroupStatus()
        {
            bool history = groups.SelectedIndex == 1;
            return versions.Items.Count == 0 ? (history ? "Nenhuma versão no histórico." : "Nenhuma candidata recente.")
                : versions.Items.Count + (history ? " no histórico." : " recente(s). A mais nova aparece primeiro.");
        }
        async Task RefreshList()
        {
            await Work("Consultando candidatas no GitHub...", async () =>
            {
                var local = FirstLifeCandidate.LocalCatalog();
                try
                {
                    var remote = await Task.Run(() => FirstLifeCandidate.Catalog());
                    entries = local.Concat(remote).ToArray();
                }
                catch (WebException)
                {
                    entries = local;
                    ShowGroup();
                    return "GitHub indisponível agora. Os testes locais continuam disponíveis.";
                }
                ShowGroup();
                return GroupStatus();
            });
        }
        void UpdateButtons()
        {
            refresh.Enabled = versions.Enabled = groups.Enabled = !busy;
            play.Enabled = !busy && versions.SelectedItems.Count == 1;
            var selected = versions.SelectedItems.Count == 1 ? versions.SelectedItems[0].Tag as FirstLifeCandidate : null;
            play.Text = selected != null && selected.IsLocal ? "Jogar teste local" : "Baixar e jogar";
        }
        async Task Work(string initial, Func<Task<string>> action)
        {
            if (busy) return;
            busy = true; UpdateButtons(); status.Text = initial;
            try { status.Text = await action(); }
            catch (Exception e)
            {
                status.Text = e is LauncherError ? e.Message : "Não foi possível concluir (" + e.GetType().Name + "). A versão diária foi preservada.";
            }
            finally { busy = false; UpdateButtons(); }
        }
    }
}

using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace MiniMundos.Launcher
{
    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            bool test = args.Length != 0;
            string mode = test ? args[0] : "";
            bool godotSmoke = (mode == "--smoke-godot" || mode == "--smoke-window") && args.Length == 3;
            string root = test
                ? Path.Combine(Path.GetTempPath(), "MiniMundos Launcher teste " + Guid.NewGuid().ToString("N"))
                : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "MiniMundos", "TestLauncher");
            try
            {
                var store = new Store(root);
                using (store.Lock())
                {
                    var catalog = store.GetCatalog();
                    if (godotSmoke)
                    {
                        store.Write("godot.txt", args[1]);
                        var game = GameProfile.All[0];
                        var run = mode == "--smoke-window" ? RunMode.WindowSmoke : RunMode.HeadlessSmoke;
                        store.Play(game, catalog.Approved, false, Console.WriteLine, run);
                        if (catalog.Candidate != null) store.Play(game, catalog.Candidate, false, Console.WriteLine, run);
                        if (catalog.Candidate != null) store.Play(game, null, true, Console.WriteLine, run);
                        File.Copy(Path.Combine(root, "logs", "launcher.log"), args[2], false);
                        return 0;
                    }
                    if (test && mode != "--smoke-ui") return 2;
                    Application.EnableVisualStyles();
                    Application.SetCompatibleTextRenderingDefault(false);
                    using (var form = new LauncherWindow(store, catalog))
                    {
                        bool passed = !test;
                        if (test) form.Shown += (sender, e) => {
                            try { form.CheckInterface(); passed = true; }
                            finally { form.Close(); }
                        };
                        Application.Run(form);
                        return passed ? 0 : 1;
                    }
                }
            }
            catch (Exception error)
            {
                string message = error is LauncherError ? error.Message
                    : error is IOException ? "O launcher já está aberto ou a pasta de teste está indisponível."
                    : "Falha ao iniciar o launcher.";
                if (test)
                {
                    if (godotSmoke && !File.Exists(args[2]))
                    {
                        string log = Path.Combine(root, "logs", "launcher.log");
                        if (File.Exists(log)) File.Copy(log, args[2]);
                        File.AppendAllText(args[2], message);
                    }
                }
                else MessageBox.Show(message, "MiniMundos", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
            finally { if (test) Store.DeleteTemporaryTree(root); }
        }
    }

    sealed class LauncherWindow : Form
    {
        static readonly Color Ink = ColorTranslator.FromHtml("#192440");
        static readonly Color Muted = ColorTranslator.FromHtml("#50617E");
        static readonly Color Accent = ColorTranslator.FromHtml("#3445AB");
        static readonly Color Paper = ColorTranslator.FromHtml("#F2F5FC");
        readonly Store store;
        Catalog catalog;
        readonly ComboBox games, versions;
        readonly Label approvedLabel, approvedSha, candidateLabel, candidateSha, status;
        readonly Button play, approved, rollback, refresh, configure;
        readonly ProgressBar progress;
        bool busy;

        public LauncherWindow(Store store, Catalog catalog)
        {
            this.store = store;
            this.catalog = catalog;
            Text = "MiniMundos | Test Launcher";
            StartPosition = FormStartPosition.CenterScreen;
            Font = new Font("Segoe UI", 10);
            AutoScaleDimensions = new SizeF(96, 96);
            AutoScaleMode = AutoScaleMode.Dpi;
            AutoScroll = true;
            ClientSize = new Size(740, 590);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            BackColor = Paper;
            ForeColor = Ink;

            var header = Card(0, 0, 740, 107, Ink);
            TextAt(header, "MiniMundos", 28, 13, 680, 52, 29, true, Color.White);
            TextAt(header, "Launcher de testes para Windows", 31, 67, 675, 25, 11, false, ColorTranslator.FromHtml("#CFD8F4"));

            TextAt(this, "Jogo", 29, 126, 265, 23, bold: true);
            games = Selector("Jogo", 30, 150, 265);
            games.Items.AddRange(GameProfile.All);
            TextAt(this, "Versão para teste", 319, 126, 390, 23, bold: true);
            versions = Selector("Versão para teste", 320, 150, 390);

            var details = Card(30, 193, 680, 140, Color.White);
            approvedLabel = TextAt(details, "", 15, 12, 650, 25, 11, true);
            approvedSha = TextAt(details, "", 16, 40, 650, 23, color: Muted);
            candidateLabel = TextAt(details, "", 15, 74, 650, 25, 11, true);
            candidateSha = TextAt(details, "", 16, 103, 650, 23, color: Muted);

            play = ActionButton("Atualizar e jogar", 30, 351, 212, async () =>
                await Play(versions.SelectedIndex == 1 ? catalog.Candidate : catalog.Approved, false), true);
            approved = ActionButton("Jogar aprovada", 254, 351, 210, async () => await Play(catalog.Approved, false));
            rollback = ActionButton("Voltar à última versão", 476, 351, 234, async () => await Play(null, true));
            refresh = ActionButton("Atualizar catálogo", 30, 405, 212, async () => await Work(async report =>
            {
                report("Consultando o catálogo no GitHub…");
                catalog = await Task.Run(() => store.RefreshCatalog(catalog));
                ShowCatalog();
                return "Catálogo atualizado · revisão " + catalog.Revision + ".";
            }));
            configure = ActionButton("Selecionar Godot", 254, 405, 210, SelectGodot);
            ActionButton("Abrir logs", 476, 405, 234, () =>
            {
                try { Process.Start(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe"), Native.Arguments(new[] { store.Folder("logs") })); }
                catch (System.ComponentModel.Win32Exception) { status.Text = "Não foi possível abrir a pasta de logs."; }
            });

            var banner = Card(30, 465, 680, 100, ColorTranslator.FromHtml("#E5EBFA"));
            TextAt(banner, "Status", 15, 9, 650, 22, bold: true);
            status = TextAt(banner, "Pronto para testar.", 15, 34, 650, 44);
            status.AccessibleName = "Status da operação";
            progress = new ProgressBar { Style = ProgressBarStyle.Marquee, Visible = false };
            progress.SetBounds(15, 84, 650, 5);
            banner.Controls.Add(progress);
            games.SelectedIndexChanged += (sender, e) => ShowCatalog();
            games.SelectedIndex = 0;
            FormClosing += (sender, e) =>
            {
                if (!busy || e.CloseReason != CloseReason.UserClosing) return;
                e.Cancel = true;
                MessageBox.Show(this, "Aguarde a operação terminar. Se o jogo estiver aberto, feche-o primeiro.", Text);
            };
        }

        GameProfile SelectedGame { get { return (GameProfile)games.SelectedItem; } }

        void ShowCatalog()
        {
            int old = versions.SelectedIndex;
            versions.Items.Clear();
            if (SelectedGame.Enabled)
            {
                versions.Items.Add("Aprovada");
                if (catalog.Candidate != null) versions.Items.Add("Candidata");
                versions.SelectedIndex = old == 1 && versions.Items.Count == 2 ? 1 : 0;
                approvedLabel.Text = "Aprovada · " + catalog.Approved.Label;
                approvedSha.Text = catalog.Approved.Sha;
                candidateLabel.Text = catalog.Candidate == null ? "Candidata indisponível" : "Candidata · " + catalog.Candidate.Label;
                candidateSha.Text = catalog.Candidate == null ? "" : catalog.Candidate.Sha;
            }
            else
            {
                approvedLabel.Text = "Perfil indisponível";
                approvedSha.Text = "Aguardando validação e autorização de teste.";
                candidateLabel.Text = candidateSha.Text = "";
            }
            UpdateControls();
        }

        void UpdateControls()
        {
            games.Enabled = refresh.Enabled = configure.Enabled = !busy;
            versions.Enabled = play.Enabled = approved.Enabled = rollback.Enabled = !busy && SelectedGame.Enabled;
            progress.Visible = busy;
        }

        void SelectGodot()
        {
            using (var dialog = new OpenFileDialog { Title = "Selecione o executável do Godot 4", Filter = "Executáveis (*.exe)|*.exe" })
                if (dialog.ShowDialog(this) == DialogResult.OK)
                {
                    try
                    {
                        store.Write("godot.txt", dialog.FileName);
                        status.Text = "Godot selecionado. A versão será conferida ao jogar.";
                    }
                    catch (IOException) { status.Text = "Não foi possível salvar a seleção do Godot."; }
                    catch (UnauthorizedAccessException) { status.Text = "Não foi possível salvar a seleção do Godot."; }
                }
        }

        async Task Play(Version version, bool goBack)
        {
            GameProfile game = SelectedGame;
            await Work(async report =>
            {
                var sha = await Task.Run(() => store.Play(game, version, goBack, report));
                return "Sessão concluída · " + sha;
            });
        }

        async Task Work(Func<Action<string>, Task<string>> operation)
        {
            if (busy) return;
            busy = true;
            UpdateControls();
            status.Text = "Preparando a operação…";
            try
            {
                var progressReporter = new Progress<string>(message => { if (busy) status.Text = message; });
                status.Text = await operation(((IProgress<string>)progressReporter).Report);
            }
            catch (Exception error)
            {
                status.Text = error is LauncherError ? error.Message
                    : "Falha na operação (" + error.GetType().Name + "). Confira os logs e o acesso à pasta de teste.";
                try { store.Log(status.Text); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
            finally
            {
                busy = false;
                UpdateControls();
            }
        }

        public void CheckInterface()
        {
            if (games.Items.Count != 5 || !play.Enabled || approvedSha.Text != catalog.Approved.Sha)
                throw new LauncherError("Estado inicial da interface inválido.");
            for (int index = 1; index < games.Items.Count; index++)
            {
                games.SelectedIndex = index;
                if (play.Enabled || versions.Enabled) throw new LauncherError("Perfil indisponível com ação habilitada.");
            }
            games.SelectedIndex = 0;
            if (!play.Enabled || versions.Items.Count != (catalog.Candidate == null ? 1 : 2))
                throw new LauncherError("Versões de MiniMundos indisponíveis.");
        }

        Panel Card(int x, int y, int width, int height, Color color)
        {
            var panel = new Panel { BackColor = color };
            panel.SetBounds(x, y, width, height);
            Controls.Add(panel);
            return panel;
        }

        static Label TextAt(Control parent, string text, int x, int y, int width, int height,
            float size = 10, bool bold = false, Color color = default(Color))
        {
            var label = new Label {
                Text = text, ForeColor = color.IsEmpty ? Ink : color,
                Font = new Font("Segoe UI", size, bold ? FontStyle.Bold : FontStyle.Regular),
                AutoEllipsis = true, UseMnemonic = false
            };
            label.SetBounds(x, y, width, height);
            parent.Controls.Add(label);
            return label;
        }

        ComboBox Selector(string name, int x, int y, int width)
        {
            var box = new ComboBox { AccessibleName = name, DropDownStyle = ComboBoxStyle.DropDownList };
            box.SetBounds(x, y, width, 30);
            Controls.Add(box);
            return box;
        }

        Button ActionButton(string text, int x, int y, int width, Action action, bool primary = false)
        {
            var button = new Button {
                Text = text, FlatStyle = FlatStyle.Flat, UseVisualStyleBackColor = false,
                BackColor = primary ? Accent : Color.White, ForeColor = primary ? Color.White : Ink
            };
            button.FlatAppearance.BorderSize = primary ? 0 : 1;
            button.FlatAppearance.BorderColor = ColorTranslator.FromHtml("#C4CFE6");
            button.SetBounds(x, y, width, 40);
            button.Click += (sender, e) => action();
            Controls.Add(button);
            return button;
        }
    }
}

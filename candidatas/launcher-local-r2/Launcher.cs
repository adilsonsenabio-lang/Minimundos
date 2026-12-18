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
            bool ownerFixture = mode == "--owner-test" && args.Length == 1;
            string root = test
                ? Path.Combine(Path.GetTempPath(), "MiniMundos Launcher teste " + Guid.NewGuid().ToString("N"))
                : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "MiniMundos", "TestLauncher");
            try
            {
                if (ownerFixture)
                {
                    string local = Path.GetFullPath(Environment.GetEnvironmentVariable("LOCALAPPDATA"));
                    if (!local.StartsWith(Path.GetTempPath(), StringComparison.OrdinalIgnoreCase) ||
                        !File.Exists(Path.Combine(local, "fixture-71"))) return 2;
                    root = Path.Combine(local, "MiniMundos", "TestLauncher");
                }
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
                    if (test && !ownerFixture && mode != "--smoke-ui") return 2;
                    Application.EnableVisualStyles();
                    Application.SetCompatibleTextRenderingDefault(false);
                    using (var form = new LauncherWindow(store, catalog))
                    {
                        bool passed = !test || ownerFixture;
                        if (test && !ownerFixture) form.Shown += (sender, e) => {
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
            finally { if (test && !ownerFixture) Store.DeleteTemporaryTree(root); }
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
        readonly Button play, approved, rollback, refresh, configure, companion;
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
            ClientSize = new Size(740, 644);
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
                await Play(SelectedCandidate ?? SelectedGame.Primary(catalog), false), true);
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

            companion = ActionButton("Abrir como companhia", 30, 459, 212, async () =>
                await Play(SelectedCandidate, false, RunMode.Companion));


            ActionButton("Candidatas First Life", 476, 459, 234, () =>
            {
                if (busy) return;
                using (var dialog = new FirstLifeCandidatesWindow(store)) dialog.ShowDialog(this);
            });

            var banner = Card(30, 519, 680, 100, ColorTranslator.FromHtml("#E5EBFA"));
            TextAt(banner, "Status", 15, 9, 650, 22, bold: true);
            status = TextAt(banner, "Pronto para testar.", 15, 34, 650, 44);
            status.AccessibleName = "Status da operação";
            progress = new ProgressBar { Style = ProgressBarStyle.Marquee, Visible = false };
            progress.SetBounds(15, 84, 650, 5);
            banner.Controls.Add(progress);
            versions.SelectedIndexChanged += (sender, e) => UpdateControls();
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

        Version SelectedCandidate { get { return versions.SelectedItem as Version; } }

        void ShowCatalog()
        {
            int old = versions.SelectedIndex;
            versions.Items.Clear();
            if (SelectedGame.IsSandbox)
            {
                versions.Items.Add("Sandbox de teste");
                versions.SelectedIndex = 0;
                approvedLabel.Text = "Sandbox · " + catalog.Sandbox.Label;
                approvedSha.Text = catalog.Sandbox.Sha;
                candidateLabel.Text = "Aceite humano pendente";
                candidateSha.Text = "";
            }
            else if (SelectedGame.Enabled)
            {
                versions.Items.Add("Aprovada");
                if (catalog.Candidate != null) versions.Items.Add(catalog.Candidate);
                versions.Items.Add(GodotAdapter.Previous);
                versions.Items.Add(GodotAdapter.Ring);
                versions.SelectedIndex = old >= 0 && old < versions.Items.Count ? old : 0;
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
            versions.Enabled = play.Enabled = rollback.Enabled = !busy && SelectedGame.Enabled;
            approved.Enabled = !busy && SelectedGame.Enabled && !SelectedGame.IsSandbox;
            if (SelectedGame.Enabled && !SelectedGame.IsSandbox)
            {
                var shown = SelectedCandidate ?? catalog.Candidate;
                if (shown != null) { candidateLabel.Text = shown.Label; candidateSha.Text = shown.Sha; }
            }
            companion.Enabled = !busy && GodotAdapter.CanCompanion(SelectedGame, SelectedCandidate);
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

        async Task Play(Version version, bool goBack, RunMode mode = RunMode.Normal)
        {
            GameProfile game = SelectedGame;
            await Work(async report =>
            {
                TestSession session = null;
                try
                {
                    var sha = await Task.Run(() => store.Play(game, version, goBack, report, mode,
                        completed: result => session = result));
                    return "Sessão concluída · " + sha;
                }
                finally
                {
                    if (session != null && mode != RunMode.Companion)
                        using (var dialog = new OwnerReportWindow(store, session)) dialog.ShowDialog(this);
                }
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
            using (var firstLife = new FirstLifeCandidatesWindow(store)) firstLife.CheckInterface();
            if (games.Items.Count != 6 || !play.Enabled || approvedSha.Text != catalog.Approved.Sha)
                throw new LauncherError("Estado inicial da interface inválido.");
            if (versions.SelectedIndex != 0 || companion.Enabled)
                throw new LauncherError("Companhia habilitada na aprovada.");
            if (catalog.Candidate != null)
            {
                versions.SelectedIndex = 1;
                if (companion.Enabled != GodotAdapter.CanCompanion(SelectedGame, catalog.Candidate))
                    throw new LauncherError("Disponibilidade incorreta na candidata.");
                versions.SelectedIndex = 2;
                if (SelectedCandidate != GodotAdapter.Previous || !companion.Enabled) throw new LauncherError("Seleção #59 indisponível.");
                versions.SelectedIndex = 0;
                if (companion.Enabled) throw new LauncherError("Companhia permaneceu habilitada na aprovada.");
                versions.SelectedIndex = 1;
            }
            games.SelectedIndex = 1;
            if (!play.Enabled || approved.Enabled || companion.Enabled || approvedSha.Text != catalog.Sandbox.Sha)
                throw new LauncherError("Alvo MiniLife indisponível.");
            for (int index = 2; index < games.Items.Count; index++)
            {
                games.SelectedIndex = index;
                if (play.Enabled || versions.Enabled) throw new LauncherError("Perfil indisponível com ação habilitada.");
            }
            games.SelectedIndex = 0;
            if (!play.Enabled || versions.Items.Count != (catalog.Candidate == null ? 3 : 4))
                throw new LauncherError("Versões de MiniMundos indisponíveis.");
            if (versions.SelectedIndex != 0 || companion.Enabled)
                throw new LauncherError("Seleção incorreta ao retornar a MiniMundos.");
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
    sealed class OwnerReportWindow : Form
    {
        readonly Store store;
        readonly TestSession session;
        readonly ComboBox outcome = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 520 };
        readonly TextBox note = new TextBox { Width = 520, MaxLength = 240 };
        readonly TextBox preview = new TextBox { Width = 520, Height = 245, Multiline = true, ReadOnly = true,
            ScrollBars = ScrollBars.Vertical };
        readonly Label destination = new Label { AutoSize = true };
        readonly Label status = new Label { AutoSize = true, MaximumSize = new Size(520, 0) };
        readonly Button send, copy, save;
        OwnerReport report;
        bool sending, previewLocked;

        public OwnerReportWindow(Store store, TestSession session)
        {
            this.store = store;
            this.session = session;
            Text = "Avaliação do proprietário";
            StartPosition = FormStartPosition.CenterParent;
            ClientSize = new Size(565, 535);
            AutoScroll = true;
            var form = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown,
                WrapContents = false, AutoScroll = true, Padding = new Padding(12) };
            Controls.Add(form);
            outcome.Items.AddRange(OwnerReport.Outcomes);
            outcome.AccessibleName = "Avaliação do proprietário";
            note.AccessibleName = "Observação opcional";
            form.Controls.Add(new Label { Text = "Sua avaliação", AutoSize = true });
            form.Controls.Add(outcome);
            form.Controls.Add(new Label { Text = "Observação opcional. Evite dados pessoais, caminhos e credenciais.", AutoSize = true });
            form.Controls.Add(note);
            form.Controls.Add(new Label { Text = "Prévia do conteúdo", AutoSize = true });
            form.Controls.Add(preview);
            form.Controls.Add(destination);
            var actions = new FlowLayoutPanel { AutoSize = true, WrapContents = false };
            form.Controls.Add(actions);
            send = AddButton(actions, "Enviar relatório ao GitHub", async () => await Send());
            copy = AddButton(actions, "Copiar e abrir destino", CopyAndOpen);
            save = AddButton(actions, "Salvar localmente", () => Guard(() =>
            {
                ReportDelivery.Save(store, report);
                status.Text = "Relatório salvo na pasta reports do launcher.";
            }));
            form.Controls.Add(status);
            outcome.SelectedIndexChanged += (sender, eventArgs) => UpdatePreview();
            note.TextChanged += (sender, eventArgs) => UpdatePreview();
            FormClosing += (sender, eventArgs) => { if (sending) eventArgs.Cancel = true; };
            UpdatePreview();
        }

        static Button AddButton(Control parent, string text, Action action)
        {
            var button = new Button { Text = text, AutoSize = true };
            button.Click += (sender, eventArgs) => action();
            parent.Controls.Add(button);
            return button;
        }

        void UpdatePreview()
        {
            report = null;
            status.Text = "";
            if (outcome.SelectedIndex >= 0)
                Guard(() => report = new OwnerReport(session, outcome.SelectedIndex, note.Text));
            preview.Text = (report == null ? session.Summary() : report.Text).Replace("\n", Environment.NewLine);
            destination.Text = report == null ? "Selecione sua avaliação para preparar o relatório."
                : report.Destination ?? "Versão sem destino autorizado. Relatório somente local.";
            UpdateButtons();
        }

        void UpdateButtons()
        {
            outcome.Enabled = note.Enabled = !sending && !previewLocked;
            send.Enabled = copy.Enabled = !sending && report != null && report.Destination != null;
            save.Enabled = !sending && report != null;
        }

        bool Confirm()
        {
            return MessageBox.Show(this, "Confirma o destino e o conteúdo exibidos na prévia?\n\n" +
                report.Destination, Text, MessageBoxButtons.YesNo, MessageBoxIcon.Question,
                MessageBoxDefaultButton.Button2) == DialogResult.Yes;
        }

        void CopyAndOpen()
        {
            if (!Confirm()) return;
            previewLocked = true;
            UpdateButtons();
            Guard(() =>
            {
                ReportDelivery.Save(store, report);
                Clipboard.SetText(report.Text);
                Process.Start(new ProcessStartInfo(report.Destination) { UseShellExecute = true });
                status.Text = "Texto copiado. Cole e publique no GitHub. Confira o ID antes de repetir.";
            });
        }

        async Task Send()
        {
            if (!Confirm()) return;
            sending = true;
            previewLocked = true;
            UpdateButtons();
            status.Text = "Verificando autenticação e ID no GitHub…";
            try
            {
                OwnerReport selected = report;
                string receipt = await Task.Run(() => ReportDelivery.ForGitHub(store).Send(
                    selected, selected.Destination, true));
                status.Text = "Comentário confirmado: " + receipt;
            }
            catch (LauncherError error) { status.Text = error.Message; }
            catch (IOException) { status.Text = "Falha ao salvar o relatório local. Envio não confirmado."; }
            catch (UnauthorizedAccessException) { status.Text = "Pasta local indisponível. Envio não confirmado."; }
            finally
            {
                sending = false;
                UpdateButtons();
            }
        }

        void Guard(Action action)
        {
            try { action(); }
            catch (LauncherError error) { status.Text = error.Message; }
            catch (IOException) { status.Text = "Não foi possível salvar o relatório local."; }
            catch (UnauthorizedAccessException) { status.Text = "Pasta de relatórios indisponível."; }
            catch (System.ComponentModel.Win32Exception) { status.Text = "Navegador indisponível. Relatório preservado localmente."; }
            catch (System.Runtime.InteropServices.ExternalException) { status.Text = "Clipboard indisponível. Relatório preservado localmente."; }
        }
    }

}

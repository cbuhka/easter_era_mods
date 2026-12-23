// Eastern Era mods window (GUI for the UE4SS console commands)
// Build on Windows without installing anything:
//   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /win32icon:EasternEraMods.ico /out:EasternEraMods.exe EasternEraMods.cs
// Put EasternEraMods.exe into ...\EasternEra\Binaries\Win64 (next to the game exe) or anywhere:
// if the mods folder is not found next to it, the window asks for the game's Win64 folder once
// (remembered in the registry, HKCU\Software\EasternEraModsGUI - no files are created).
// Talks to the game through ue4ss\Mods\GuiBridge\cmd.txt (commands) and out.txt (answers).

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Text;
using System.Windows.Forms;
using Microsoft.Win32;

namespace EasternEraMods
{
    static class Theme
    {
        public static readonly Color Back = Color.Black;
        public static readonly Color Green = Color.FromArgb(0, 224, 0);
        public static readonly Color Bright = Color.FromArgb(51, 255, 51);
        public static readonly Color Dim = Color.FromArgb(0, 128, 43);
        public static readonly Color Off = Color.FromArgb(0, 70, 25);
        public static readonly Color Line = Color.FromArgb(34, 34, 34);
        public static readonly Font Mono = new Font("Consolas", 10f);
        public static readonly Font Title = new Font("Consolas", 15f, FontStyle.Bold);
        public static readonly Font Small = new Font("Consolas", 8.5f);
    }

    // [ ] / [X] toggle drawn as text
    class Toggle : Label
    {
        bool on;
        string caption;
        public event EventHandler Changed;
        public Toggle(string caption)
        {
            this.caption = caption;
            AutoSize = true; Font = Theme.Mono; ForeColor = Theme.Green; BackColor = Theme.Back;
            Cursor = Cursors.Hand;
            Click += delegate { if (Enabled2) { Checked = !Checked; if (Changed != null) Changed(this, EventArgs.Empty); } };
            Redraw();
        }
        public bool Enabled2 = true;
        public bool Checked { get { return on; } set { on = value; Redraw(); } }
        void Redraw() { Text = (on ? "[X] " : "[ ] ") + caption; }
    }

    class Btn : Label
    {
        public Btn(string text, EventHandler click)
        {
            Text = text; AutoSize = false; TextAlign = ContentAlignment.MiddleCenter;
            Font = Theme.Mono; ForeColor = Theme.Green; BackColor = Theme.Back;
            BorderStyle = BorderStyle.FixedSingle; Cursor = Cursors.Hand;
            Size = new Size(Math.Max(34, 10 + 9 * text.Length), 24);
            Click += click;
            MouseEnter += delegate { ForeColor = Theme.Bright; };
            MouseLeave += delegate { ForeColor = Theme.Green; };
        }
    }

    class MainForm : Form
    {
        const string RegKey = @"Software\EasternEraModsGUI";
        const string GameProcess = "EasternEra-Win64-Shipping";

        string bridgeDir;           // ...\ue4ss\Mods\GuiBridge
        string catalogPath;         // ...\ue4ss\Mods\SectResources\item_catalog.txt
        long lastSeq = 0;
        DateTime lastPong = DateTime.MinValue;
        bool connected = false;
        int tick = 0;

        Label status;
        TextBox log;
        Label repVal, prosperVal;
        readonly List<Toggle> toggles = new List<Toggle>();
        readonly Dictionary<Toggle, Func<bool, string>> toggleCmd = new Dictionary<Toggle, Func<bool, string>>();
        readonly Dictionary<Toggle, Func<string>> repeatCmd = new Dictionary<Toggle, Func<string>>();
        readonly Dictionary<string, TextBox> numbers = new Dictionary<string, TextBox>();
        ComboBox giveItem, bookType, bookRank;
        TextBox giveFilter;
        readonly List<string> allIds = new List<string>();
        readonly List<string> allNames = new List<string>();
        readonly List<string> itemIds = new List<string>();
        bool inWorld = false;
        DateTime worldSince = DateTime.MinValue;   // when "in a world" was first seen after (re)connecting
        bool applied = false;                      // ticked modes re-applied for this world
        Toggle newgameToggle;

        public MainForm()
        {
            Text = "Eastern Era mods - powered by Claude AI";
            BackColor = Theme.Back; ForeColor = Theme.Green; Font = Theme.Mono;
            FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
            ClientSize = new Size(760, 576);
            StartPosition = FormStartPosition.Manual;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            FindPaths();
            BuildUi();
            LoadSettings();

            var timer = new Timer { Interval = 500 };
            timer.Tick += delegate { OnTick(); };
            timer.Start();
            FormClosing += delegate { AllOffOnClose(); SaveSettings(); };
        }

        // ---------- paths ----------
        static bool IsWin64(string dir)
        {
            return dir != null && Directory.Exists(Path.Combine(dir, @"ue4ss\Mods\GuiBridge"));
        }

        void FindPaths()
        {
            string exeDir = AppDomain.CurrentDomain.BaseDirectory;
            string win64 = null;
            foreach (var c in new[] { exeDir, Path.Combine(exeDir, @"EasternEra\Binaries\Win64"), Path.Combine(exeDir, ".."), Path.Combine(exeDir, @"..\.."), Path.Combine(exeDir, @"..\..\..") })
                if (IsWin64(c)) { win64 = Path.GetFullPath(c); break; }
            if (win64 == null)
            {
                string saved = RegGet("Win64", null);
                if (IsWin64(saved)) win64 = saved;
            }
            if (win64 == null)
            {
                using (var dlg = new FolderBrowserDialog())
                {
                    dlg.Description = "Game folder ...\\EasternEra\\Binaries\\Win64 (with ue4ss\\Mods\\GuiBridge)";
                    while (win64 == null && dlg.ShowDialog() == DialogResult.OK)
                        if (IsWin64(dlg.SelectedPath)) win64 = dlg.SelectedPath;
                }
                if (win64 == null) { Environment.Exit(0); }
                RegSet("Win64", win64);
            }
            bridgeDir = Path.Combine(win64, @"ue4ss\Mods\GuiBridge");
            catalogPath = Path.Combine(win64, @"ue4ss\Mods\SectResources\item_catalog.txt");
        }

        // ---------- ui ----------
        Label Text0(string s, int x, int y, Color c, Font f)
        {
            var l = new Label { Text = s, Location = new Point(x, y), AutoSize = true, ForeColor = c, BackColor = Theme.Back, Font = f };
            Controls.Add(l); return l;
        }

        TextBox Num(string key, string def, int x, int y, int w)
        {
            var t = new TextBox { Text = def, Location = new Point(x, y), Width = w, BackColor = Theme.Back, ForeColor = Theme.Green,
                BorderStyle = BorderStyle.FixedSingle, Font = Theme.Mono };
            Controls.Add(t); numbers[key] = t; return t;
        }

        Toggle Tog(string caption, int x, int y, Func<bool, string> cmd, Func<string> repeat)
        {
            var t = new Toggle(caption) { Location = new Point(x, y) };
            t.Changed += delegate
            {
                if (cmd != null) Send(cmd(t.Checked));
                else if (t.Checked && repeat != null) Send(repeat());
                SaveSettings();
            };
            Controls.Add(t); toggles.Add(t);
            if (cmd != null) toggleCmd[t] = cmd;
            if (repeat != null) repeatCmd[t] = repeat;
            return t;
        }

        void Add(Control c, int x, int y) { c.Location = new Point(x, y); Controls.Add(c); }

        static void DarkCombo(ComboBox c)
        {
            c.DrawMode = DrawMode.OwnerDrawFixed;
            c.DropDownStyle = ComboBoxStyle.DropDownList;
            c.FlatStyle = FlatStyle.Flat;
            c.BackColor = Theme.Back; c.ForeColor = Theme.Green; c.Font = Theme.Mono;
            c.DrawItem += (s, e) =>
            {
                bool sel = (e.State & DrawItemState.Selected) != 0;
                using (var b = new SolidBrush(sel ? Theme.Off : Theme.Back)) e.Graphics.FillRectangle(b, e.Bounds);
                if (e.Index >= 0)
                    TextRenderer.DrawText(e.Graphics, c.Items[e.Index].ToString(), c.Font, e.Bounds,
                        sel ? Theme.Bright : Theme.Green, TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
            };
        }

        ComboBox Combo(int x, int y, int w, string[] items)
        {
            var c = new ComboBox { Location = new Point(x, y), Width = w };
            DarkCombo(c);
            if (items != null) c.Items.AddRange(items);
            if (c.Items.Count > 0) c.SelectedIndex = 0;
            Controls.Add(c); return c;
        }

        int N(string key, int def)
        {
            int v; return int.TryParse(numbers[key].Text.Trim(), out v) ? v : def;
        }

        void BuildUi()
        {
            var title = Text0("EASTERN ERA SKYWARD HEARTH 1.3.*", 0, 14, Theme.Bright, Theme.Title);
            title.AutoSize = false; title.Width = ClientSize.Width; title.TextAlign = ContentAlignment.MiddleCenter; title.Height = 28;
            status = Text0("GAME: OFF", 0, 44, Theme.Dim, Theme.Small);
            status.AutoSize = false; status.Width = ClientSize.Width; status.TextAlign = ContentAlignment.MiddleCenter;

            int c1 = 30, c2 = 290, c3 = 540, y = 80, dy = 30;
            // column 1
            Tog("IMMORTAL", c1, y, on => on ? "immortal on" : "immortal off", null);
            Tog("NEEDS ON", c1, y + dy, on => on ? "needs on" : "needs off", null);
            Tog("WORK ON", c1, y + 2 * dy, on => on ? "work on" : "work off", null);
            Tog("SKILLS", c1, y + 3 * dy, null, () => "skills " + N("skills", 20));
            Num("skills", "20", c1 + 100, y + 3 * dy - 2, 50);
            Add(new Btn("=", delegate { Send("skills " + N("skills", 20)); }), c1 + 156, y + 3 * dy - 3);
            // column 2
            Tog("ARTAUTO", c2, y, on => on ? "artauto on" : "artauto off", null);
            Tog("QIMAX", c2, y + dy, on => on ? "qimax " + N("qimax", 5000) : "qimax off", null);
            Num("qimax", "5000", c2 + 100, y + dy - 2, 60);
            Add(new Btn("=", delegate { Send("qimax " + N("qimax", 5000)); }), c2 + 166, y + dy - 3);
            Tog("QIFILL", c2, y + 2 * dy, null, () => "qifill");
            Tog("FASTBREAK", c2, y + 3 * dy, on => on ? "fastbreak" : "fastbreak off", null);
            // column 3
            Tog("NO SPEND", c3, y, on => on ? "nospend on" : "nospend off", null);

            // money
            y = 230;
            Text0("FCOIN", c1, y + 2, Theme.Green, Theme.Mono);
            Num("fcoin", "100000", c1 + 70, y, 100);
            Add(new Btn("+", delegate { Send("fcoin " + N("fcoin", 0)); }), c1 + 176, y - 1);
            Text0("COIN", c1, y + 34, Theme.Green, Theme.Mono);
            Num("coin", "10000", c1 + 70, y + 32, 100);
            Add(new Btn("+", delegate { Send("coin " + N("coin", 0)); }), c1 + 176, y + 31);

            Text0("REP", c2 + 120, y + 2, Theme.Green, Theme.Mono);
            repVal = Text0("[?]", c2 + 205, y + 2, Theme.Dim, Theme.Mono);
            Num("rep", "1000", c2 + 290, y, 70);
            Add(new Btn("+", delegate { Send("rep " + N("rep", 0)); Send("get"); }), c2 + 366, y - 1);
            Text0("PROSPER", c2 + 120, y + 34, Theme.Green, Theme.Mono);
            prosperVal = Text0("[?]", c2 + 205, y + 34, Theme.Dim, Theme.Mono);
            Num("prosper", "500", c2 + 290, y + 32, 70);
            Add(new Btn("+", delegate { Send("prosper " + N("prosper", 0)); Send("get"); }), c2 + 366, y + 31);

            // items
            y = 320;
            Text0("GIVE", c1, y + 3, Theme.Green, Theme.Mono);
            giveFilter = new TextBox { Location = new Point(c1 + 70, y), Width = 90, BackColor = Theme.Back, ForeColor = Theme.Green,
                BorderStyle = BorderStyle.FixedSingle, Font = Theme.Mono };
            Controls.Add(giveFilter);
            giveItem = new ComboBox { Location = new Point(c1 + 166, y), Width = 264, MaxDropDownItems = 20 };
            DarkCombo(giveItem);
            Controls.Add(giveItem);
            LoadCatalog();
            giveFilter.TextChanged += delegate { FillGive(giveFilter.Text); };
            Num("give", "100", c1 + 440, y, 70);
            Add(new Btn("+", delegate { GiveSelected(); }), c1 + 516, y - 1);

            Text0("BOOKS", c1, y + 37, Theme.Green, Theme.Mono);
            bookType = Combo(c1 + 70, y + 34, 120, new[] { "internal", "moves", "passive", "light", "skill", "all" });
            bookRank = Combo(c1 + 196, y + 34, 50, new[] { "s", "a", "b", "c" });
            Num("books", "1", c1 + 252, y + 34, 50);
            Add(new Btn("+", delegate { Send("books " + bookType.Text + " " + bookRank.Text + " " + N("books", 1)); }), c1 + 308, y + 33);
            Add(new Btn("-", delegate { Send("booksdel " + bookType.Text + " " + bookRank.Text + " " + N("books", 1)); }), c1 + 348, y + 33);

            newgameToggle = Tog("NEWGAME MAX", c1, y + 74, null, () => "newgame max");

            // log
            log = new TextBox { Location = new Point(14, 430), Size = new Size(732, 118), Multiline = true, ReadOnly = true,
                BackColor = Color.FromArgb(2, 10, 2), ForeColor = Theme.Green, BorderStyle = BorderStyle.FixedSingle,
                Font = Theme.Small, ScrollBars = ScrollBars.Vertical };
            Controls.Add(log);

            var credit = Text0("POWERED BY CLAUDE AI", 0, 553, Theme.Dim, Theme.Small);
            credit.AutoSize = false; credit.Width = ClientSize.Width - 14; credit.TextAlign = ContentAlignment.MiddleRight;
        }

        void LoadCatalog()
        {
            try
            {
                foreach (var line in File.ReadAllLines(catalogPath, Encoding.UTF8))
                {
                    var p = line.Split(new[] { '\t' });
                    if (p.Length < 3) continue;
                    if (p[1] == "6") continue; // books have their own row
                    allIds.Add(p[0]);
                    allNames.Add(p[2] + "  [" + p[0] + "]");
                }
                FillGive("");
            }
            catch (Exception e) { Log("catalog not found: " + e.Message); }
        }

        void FillGive(string filter)
        {
            string f = (filter ?? "").Trim().ToLowerInvariant();
            giveItem.BeginUpdate();
            giveItem.Items.Clear(); itemIds.Clear();
            for (int i = 0; i < allIds.Count; i++)
                if (f == "" || allNames[i].ToLowerInvariant().Contains(f)) { itemIds.Add(allIds[i]); giveItem.Items.Add(allNames[i]); }
            giveItem.EndUpdate();
            if (giveItem.Items.Count > 0) giveItem.SelectedIndex = 0;
        }

        void GiveSelected()
        {
            string id = null;
            int i = giveItem.SelectedIndex;
            if (i >= 0 && i < itemIds.Count) id = itemIds[i];
            if (string.IsNullOrEmpty(id)) return;
            Send("give " + id + " " + N("give", 1));
        }

        // ---------- bridge ----------
        // commands go out one per tick (0.5 s), so the game is never hit with a burst
        readonly Queue<string> outbox = new Queue<string>();

        void Send(string cmd)
        {
            bool service = cmd == "ping" || cmd == "get";
            if (!connected && !service) { Log("not connected: " + cmd); return; }
            if (service) { Write(cmd); return; }
            outbox.Enqueue(cmd);
        }

        void Write(string cmd)
        {
            try { File.AppendAllText(Path.Combine(bridgeDir, "cmd.txt"), cmd + "\r\n"); }
            catch (Exception e) { Log("write failed: " + e.Message); return; }
            if (cmd != "ping" && cmd != "get" && !IsOff(cmd)) Log("> " + cmd);
        }

        static bool IsOff(string line) { return line.EndsWith(" off") || line.Contains(" off "); }

        // closing the window switches every mode off in the game (written straight to the bridge)
        void AllOffOnClose()
        {
            if (Process.GetProcessesByName(GameProcess).Length == 0) return;
            var off = new[] { "immortal off", "needs off", "work off", "qimax off", "artauto off",
                              "fastbreak off", "nospend off", "nospend post off" };
            try { File.AppendAllText(Path.Combine(bridgeDir, "cmd.txt"), string.Join("\r\n", off) + "\r\n"); }
            catch { }
        }

        void Log(string s)
        {
            log.AppendText(DateTime.Now.ToString("HH:mm:ss ") + s + "\r\n");
            if (log.Lines.Length > 300) log.Lines = new List<string>(log.Lines).GetRange(150, log.Lines.Length - 150).ToArray();
        }

        void ReadOut()
        {
            string path = Path.Combine(bridgeDir, "out.txt");
            string[] lines;
            try
            {
                using (var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                using (var sr = new StreamReader(fs)) lines = sr.ReadToEnd().Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
            }
            catch { return; }
            long maxSeq = 0;
            foreach (var l in lines)
            {
                if (!l.StartsWith("#")) continue;
                int sp = l.IndexOf(' ');
                long seq;
                if (sp < 0 || !long.TryParse(l.Substring(1, sp - 1), out seq)) continue;
                if (seq > maxSeq) maxSeq = seq;
                if (seq <= lastSeq) continue;
                string rest = l.Substring(sp + 1);
                string body = rest.Length > 9 ? rest.Substring(9) : rest; // drop "HH:MM:SS "
                if (body == "pong") lastPong = DateTime.Now;
                else if (body.StartsWith("map change"))
                {
                    foreach (var t in toggles) if (t != newgameToggle) t.Checked = false;
                    SaveSettings();
                }
                else if (body.StartsWith("val ")) ShowValues(body);
                else if (IsOff(body)) { }            // switching off is shown by the empty tick only
                else Log(body);
            }
            if (maxSeq < lastSeq) lastSeq = 0; // file was reset
            else lastSeq = maxSeq;
        }

        void ShowValues(string body)
        {
            foreach (var part in body.Split(new[] { ' ' }))
            {
                var kv = part.Split(new[] { '=' });
                if (kv.Length != 2) continue;
                if (kv[0] == "rep")
                {
                    repVal.Text = "[" + kv[1] + "]";
                    bool w = kv[1] != "?";
                    if (w && !inWorld) worldSince = DateTime.Now;
                    if (!w) applied = false;
                    inWorld = w;
                }
                if (kv[0] == "prosper") prosperVal.Text = "[" + kv[1] + "]";
            }
        }

        void OnTick()
        {
            tick++;
            bool running = Process.GetProcessesByName(GameProcess).Length > 0;
            if (running && tick % 6 == 1) Send("ping");
            if (outbox.Count > 0)
            {
                if (connected) Write(outbox.Dequeue());
                else outbox.Clear();
            }
            ReadOut();
            bool nowConnected = running && (DateTime.Now - lastPong).TotalSeconds < 8;
            if (nowConnected && !connected)
            {
                connected = true;
                Log("connected");
                inWorld = false; applied = false;    // wait for the world before switching modes on
                Send("get");
            }
            else if (!nowConnected && connected) { connected = false; applied = false; inWorld = false; Log("connection lost"); }

            // switch ticked modes on only in a loaded world, 15 s after it appeared
            if (connected && inWorld && !applied && (DateTime.Now - worldSince).TotalSeconds >= 15)
            {
                applied = true;
                Log("world loaded");
            }
            status.Text = !running ? "GAME: OFF" : connected ? "GAME: CONNECTED" : "GAME: ON // BRIDGE: NO";
            status.ForeColor = connected ? Theme.Green : Theme.Dim;
            foreach (var t in toggles) { t.Enabled2 = connected; t.ForeColor = connected ? Theme.Green : Theme.Off; }

            if (connected)
            {
                if (tick % 18 == 3) Send("get");
                if (tick % 20 == 0)                    // repeat "frozen" one-shot commands every 10 s
                    foreach (var kv in repeatCmd)
                    {
                        if (!kv.Key.Checked) continue;
                        if (kv.Key == newgameToggle) { if (!inWorld) Send(kv.Value()); }
                        else if (applied) Send(kv.Value());
                    }
            }
        }

        // ---------- settings (registry only) ----------
        static string RegGet(string name, string def)
        {
            using (var k = Registry.CurrentUser.OpenSubKey(RegKey)) { var v = k == null ? null : k.GetValue(name) as string; return v ?? def; }
        }
        static void RegSet(string name, string value)
        {
            using (var k = Registry.CurrentUser.CreateSubKey(RegKey)) k.SetValue(name, value);
        }

        void LoadSettings()
        {
            int x, y;
            if (int.TryParse(RegGet("X", ""), out x) && int.TryParse(RegGet("Y", ""), out y)) Location = new Point(x, y);
            else StartPosition = FormStartPosition.CenterScreen;
            TopMost = RegGet("TopMost", "1") == "1";
            foreach (var kv in numbers) kv.Value.Text = RegGet("n_" + kv.Key, kv.Value.Text);
            foreach (var t in toggles)
                t.Checked = t == newgameToggle && RegGet("t_" + t.Text.Substring(4), "0") == "1";
        }

        void SaveSettings()
        {
            try
            {
                if (WindowState == FormWindowState.Normal) { RegSet("X", Location.X.ToString()); RegSet("Y", Location.Y.ToString()); }
                foreach (var kv in numbers) RegSet("n_" + kv.Key, kv.Value.Text);
                foreach (var t in toggles) RegSet("t_" + t.Text.Substring(4), t.Checked ? "1" : "0");
            }
            catch { }
        }

        static void ShowError(Exception e)
        {
            MessageBox.Show(e.ToString(), "Eastern Era mods - error", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }

        [STAThread]
        static void Main()
        {
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
            Application.ThreadException += (s, a) => ShowError(a.Exception);
            AppDomain.CurrentDomain.UnhandledException += (s, a) => ShowError(a.ExceptionObject as Exception ?? new Exception("unknown error"));
            try
            {
                // no visual styles: classic controls keep the black/green colors (themed ones ignore them)
                Application.Run(new MainForm());
            }
            catch (Exception e) { ShowError(e); }
        }
    }
}

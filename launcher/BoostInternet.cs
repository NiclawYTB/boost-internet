using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Windows.Forms;

[assembly: AssemblyTitle("Boost Internet")]
[assembly: AssemblyVersion("1.1.0.0")]

static class Program
{
    static string dir;

    [STAThread]
    static void Main()
    {
        try { Extract(); }
        catch (Exception ex) { MessageBox.Show("Impossible de preparer les scripts : " + ex.Message, "Boost Internet", MessageBoxButtons.OK, MessageBoxIcon.Error); return; }
        Application.EnableVisualStyles();
        Application.Run(new MainForm());
    }

    // Extrait les scripts embarques dans un dossier temporaire propre a cette version.
    static void Extract()
    {
        Assembly asm = Assembly.GetExecutingAssembly();
        string hash;
        using (SHA1 sha = SHA1.Create())
        using (FileStream fs = File.OpenRead(asm.Location))
            hash = BitConverter.ToString(sha.ComputeHash(fs)).Replace("-", "").Substring(0, 10);
        dir = Path.Combine(Path.GetTempPath(), "BoostInternet-" + hash);
        Directory.CreateDirectory(dir);
        foreach (string name in asm.GetManifestResourceNames())
        {
            using (Stream s = asm.GetManifestResourceStream(name))
            using (FileStream o = File.Create(Path.Combine(dir, name)))
                s.CopyTo(o);
        }
    }

    // Lance un script PowerShell. admin = true : fenetre administrateur (UAC) qui reste ouverte a la fin.
    public static void Run(string script, bool admin, bool sta)
    {
        string path = Path.Combine(dir, script);
        string ps = "powershell.exe -NoProfile -ExecutionPolicy Bypass " + (sta ? "-STA " : "") + "-File \"" + path + "\"";
        ProcessStartInfo psi = new ProcessStartInfo();
        psi.WorkingDirectory = dir;
        if (script == "Dashboard-Boost.ps1")
        {
            psi.FileName = "powershell.exe";
            psi.Arguments = "-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + path + "\"";
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
        }
        else
        {
            psi.FileName = "cmd.exe";
            psi.Arguments = "/c " + ps + (script == "Boost-Connexion.ps1" && admin && Revert ? " -Revert" : "") + " & echo. & pause";
            psi.UseShellExecute = true;
            if (admin) psi.Verb = "runas";
        }
        try { Process.Start(psi); }
        catch (System.ComponentModel.Win32Exception) { /* UAC refuse : rien a faire */ }
    }

    public static bool Revert;

    // Ouvre le rapport (html ou txt) le plus recent genere sur le Bureau par les scripts.
    public static void OpenLatestReport()
    {
        string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        FileInfo best = null;
        foreach (string pattern in new string[] { "Rapport-Boost-Connexion-*.html", "Diagnostic-Reseau-*.txt" })
            foreach (string file in Directory.GetFiles(desktop, pattern))
            {
                FileInfo fi = new FileInfo(file);
                if (best == null || fi.LastWriteTime > best.LastWriteTime) best = fi;
            }
        if (best == null) { MessageBox.Show("Aucun rapport trouve sur le Bureau. Lance d abord un boost ou un diagnostic.", "Boost Internet"); return; }
        Process.Start(new ProcessStartInfo(best.FullName) { UseShellExecute = true });
    }
}

class MainForm : Form
{
    public MainForm()
    {
        Text = "Boost Internet";
        ClientSize = new Size(440, 500);
        FormBorderStyle = FormBorderStyle.FixedSingle;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        Font = new Font("Segoe UI", 10);

        Label title = new Label();
        title.Text = "Boost Internet";
        title.Font = new Font("Segoe UI", 16, FontStyle.Bold);
        title.SetBounds(20, 14, 400, 34);
        Controls.Add(title);

        Label sub = new Label();
        sub.Text = "Mesure avant/apres, reglages surs, tout est annulable.";
        sub.ForeColor = Color.DimGray;
        sub.SetBounds(22, 50, 400, 22);
        Controls.Add(sub);

        AddButton(0, "Booster ma connexion", "Mesure, optimise, rapport sur le Bureau (administrateur)", delegate { Program.Revert = false; Program.Run("Boost-Connexion.ps1", true, false); });
        AddButton(1, "Annuler les reglages", "Remet les reglages d'origine sauvegardes (administrateur)", delegate { Program.Revert = true; Program.Run("Boost-Connexion.ps1", true, false); Program.Revert = false; });
        AddButton(2, "Diagnostic reseau", "Lecture seule : cartes, DNS, passerelle, erreurs", delegate { Program.Revert = false; Program.Run("Diagnostic-Reseau.ps1", false, false); });
        AddButton(3, "Suivi de stabilite (1 min)", "Lecture seule : latence et pertes, export CSV", delegate { Program.Revert = false; Program.Run("Suivi-Connexion.ps1", false, false); });
        AddButton(4, "Tableau de bord en direct", "Ping, jitter, graphique, test de debit a la demande", delegate { Program.Revert = false; Program.Run("Dashboard-Boost.ps1", false, true); });
        AddButton(5, "Ouvrir le dernier rapport", "Ouvre le rapport le plus recent depuis le Bureau", delegate { Program.OpenLatestReport(); });

        LinkLabel link = new LinkLabel();
        link.Text = "Boost Internet 1.1.0 - github.com/NiclawYTB/boost-internet";
        link.Font = new Font("Segoe UI", 8.5f);
        link.SetBounds(22, 474, 400, 18);
        link.LinkClicked += delegate { Process.Start("https://github.com/NiclawYTB/boost-internet"); };
        Controls.Add(link);
    }

    void AddButton(int i, string text, string hint, EventHandler click)
    {
        Button b = new Button();
        b.Text = text;
        b.SetBounds(20, 86 + i * 64, 400, 34);
        b.Font = new Font("Segoe UI", 10, FontStyle.Bold);
        b.Click += click;
        Controls.Add(b);
        Label l = new Label();
        l.Text = hint;
        l.ForeColor = Color.DimGray;
        l.Font = new Font("Segoe UI", 8.5f);
        l.SetBounds(22, 122 + i * 64, 400, 18);
        Controls.Add(l);
    }
}
